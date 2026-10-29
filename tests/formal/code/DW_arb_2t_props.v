// Port-level properties of DW_arb_2t (flow/formal.py), from the
// contract in rtl/dw/DW_arb_2t.v's header, doc/families/code.md
// ("Arbiters") and doc/ip/DW_arb_2t.md. Only ghost state rebuilt from the
// ports; nothing here reads the implementation.
//   C1 effective requests req = enable ? request & ~mask : 0
//   C2 owner = the requester granted by the previous decision (a park is
//      not an owner)
//   C3 lock: owner exists, enable = 1 and lock[owner] = 1 -> the owner keeps
//      the grant whatever the requests or masks; locked = 1
//   C4 otherwise, among the effective requests with the lowest prior value
//      (prior[i*p_width +: p_width]), the first one after the last granted
//      index L (wrapping) wins. L starts at n-1 and moves to every new owner
//   C5 nothing granted: park_mode 1 -> grant = 1 << park_index, parked = 1;
//      park_mode 0 -> grant = 0, parked = 0; granted = a requester holds
//      the grant (not a park)
//   C6 grant_index = binary index of grant (granted or parked), 0 otherwise
//   C7 output_mode 1: the outputs show the decision of the last clock edge;
//      0: the current decision
//   C8 rst_n / init_n: no owner, L back to n-1; registered outputs take the
//      no-request decision (parked when park_mode)
//   G  generic consequences checked separately: grant one-hot or 0, a
//      grant (not a lock) goes to an effective requester of the lowest
//      prior value
//   F  fairness within the tier (follows from C4, checked separately and
//      from the outputs alone): a requester that stays in the lowest tier
//      is granted within n unlocked decisions (lock cycles pause the count)
module DW_arb_2t_props #(parameter n = 4, parameter p_width = 2, parameter park_mode = 1,
                         parameter park_index = 0, parameter output_mode = 1) (
  input clk, rst_n, init_n, enable,
  input [n-1:0] request,
  input [n*p_width-1:0] prior,
  input [n-1:0] lock, mask,
  input parked, granted, locked,
  input [n-1:0] grant,
  input [((n > 1) ? $clog2(n) : 1)-1:0] grant_index
);
  localparam integer IW = (n > 1) ? $clog2(n) : 1;
  localparam integer LW = IW + 1;
  localparam integer RW = $clog2(n + 1);
  reg          init = 1'b1;
  reg          ov = 1'b0;                     // ghost owner exists (C2)
  reg [IW-1:0] oi = 0;                        // ghost owner index
  reg [LW-1:0] L = n - 1;                     // ghost last granted index (C4)
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};   // C1

  // C4: the lowest prior value among the effective requests, its tier
  function [p_width-1:0] minpri(input [n-1:0] r, input [n*p_width-1:0] p);
    integer m; reg f;
    begin
      minpri = 0; f = 0;
      for (m = 0; m < n; m = m + 1)
        if (r[m] && (!f || p[m*p_width +: p_width] < minpri)) begin
          f = 1; minpri = p[m*p_width +: p_width];
        end
    end
  endfunction
  wire [p_width-1:0] mn = minpri(req, prior);
  reg  [n-1:0] tier;

  // the current decision
  wire         dl = enable && ov && lock[oi];                   // C3
  reg          da, dp;                        // granted / parked
  reg [n-1:0]  dg;
  reg [IW-1:0] dx;
  integer k, j;
  always @* begin
    da = 0; dg = 0; dx = 0; k = 0; j = 0;
    for (k = 0; k < n; k = k + 1) tier[k] = req[k] && prior[k*p_width +: p_width] == mn;
    if (dl) begin da = 1; dg = {{(n-1){1'b0}}, 1'b1} << oi; dx = oi; end
    else
      for (k = 1; k <= n; k = k + 1) begin                      // scan from L+1 around
        j = (L + k) % n;
        if (!da && tier[j]) begin da = 1; dg = {{(n-1){1'b0}}, 1'b1} << j; dx = j; end
      end
    dp = !da && park_mode != 0;                                 // C5
    if (dp) begin dg = {{(n-1){1'b0}}, 1'b1} << park_index; dx = park_index; end  // C6
  end

  // the decision of the last edge (C7), reset to the no-request one (C8)
  reg          pa = 1'b0, pl = 1'b0, pp = (park_mode != 0);
  reg [n-1:0]  pg = (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
  reg [IW-1:0] px = (park_mode != 0) ? park_index : 0;
  reg [n-1:0]  preq = 0;
  reg [n*p_width-1:0] ppri = 0;
  wire         ea = output_mode ? pa : da;
  wire         el = output_mode ? pl : dl;
  wire         ep = output_mode ? pp : dp;
  wire [n-1:0] eg = output_mode ? pg : dg;
  wire [IW-1:0] ex = output_mode ? px : dx;
  wire [n-1:0] ereq = output_mode ? preq : req;                 // requests behind the shown decision
  wire [n*p_width-1:0] epri = output_mode ? ppri : prior;
  wire [p_width-1:0] emn = minpri(ereq, epri);

  // F, from the outputs only
  reg [RW-1:0] wait_c [0:n-1];
  integer w;
  initial for (w = 0; w < n; w = w + 1) wait_c[w] = 0;

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n || !init_n) begin                                // C8
      ov <= 1'b0; oi <= 0; L <= n - 1; preq <= 0; ppri <= 0;
      pa <= 1'b0; pl <= 1'b0; pp <= (park_mode != 0);
      pg <= (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
      px <= (park_mode != 0) ? park_index : 0;
      for (w = 0; w < n; w = w + 1) wait_c[w] <= 0;
    end else begin
      ov <= da; oi <= da ? dx : 0;                              // C2
      if (da) L <= dx;                                          // C4
      pa <= da; pl <= dl; pp <= dp; pg <= dg; px <= dx; preq <= req; ppri <= prior;
      for (w = 0; w < n; w = w + 1)
        if (!(ereq[w] && epri[w*p_width +: p_width] == emn) || grant[w]) wait_c[w] <= 0;
        else if (!locked) wait_c[w] <= wait_c[w] + 1'b1;
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);
    if (!init && rst_n) begin
      assert(grant == eg);                                      // C3, C4, C5, C7
      assert(granted == ea);                                    // C5
      assert(parked == ep);                                     // C5
      assert(locked == el);                                     // C3
      assert(grant_index == ex);                                // C6
      // G
      assert((grant & (grant - 1'b1)) == 0);
      assert(!(parked && granted));
      assert((granted || parked) == (grant != 0));
      if (parked) assert(grant == ({{(n-1){1'b0}}, 1'b1} << park_index));
      if (locked) assert(granted);
      if (granted && !locked) assert((grant & ereq) != 0 && epri[grant_index*p_width +: p_width] == emn);
      for (w = 0; w < n; w = w + 1) begin
        if (grant[w]) assert(grant_index == w);
        assert(wait_c[w] < n);                                  // F
      end
    end
    // reachability of every mode
    cover(rst_n && init_n && locked && ereq[0] && !grant[0]);  // a lock beats a request
    cover(rst_n && init_n && granted && !locked && grant[n-1] && ereq[0] &&
          epri[(n-1)*p_width +: p_width] < epri[0 +: p_width]); // the tier beats the rotation
    cover(rst_n && init_n && granted && !locked && grant[1] && ereq[0] &&
          epri[0 +: p_width] == epri[p_width +: p_width]);       // the rotation within a tier
    cover(rst_n && init_n && wait_c[0] == n - 1);               // F is tight
    if (park_mode != 0) cover(rst_n && init_n && parked);
    else                cover(rst_n && init_n && !granted && grant == 0);
  end
endmodule
