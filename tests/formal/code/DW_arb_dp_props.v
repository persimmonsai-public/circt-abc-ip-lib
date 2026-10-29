// Port-level properties of DW_arb_dp (flow/formal.py), from the
// contract in rtl/dw/DW_arb_dp.v's header, doc/families/code.md
// ("Arbiters") and doc/ip/DW_arb_dp.md. Only ghost state rebuilt from the
// ports; nothing here reads the implementation.
//   C1 effective requests req = enable ? request & ~mask : 0
//   C2 owner = the requester granted by the previous decision (a park is
//      not an owner)
//   C3 lock: owner exists, enable = 1 and lock[owner] = 1 -> the owner keeps
//      the grant whatever the requests or masks; locked = 1
//   C4 otherwise the effective request with the lowest prior value wins
//      (prior[i*ceil(log2 n) +: ceil(log2 n)]), ties to the lowest index
//   C5 nothing granted: park_mode 1 -> grant = 1 << park_index, parked = 1;
//      park_mode 0 -> grant = 0, parked = 0; granted = a requester holds
//      the grant (not a park)
//   C6 grant_index = binary index of grant (granted or parked), 0 otherwise
//   C7 output_mode 1: the outputs show the decision of the last clock edge;
//      0: the current decision
//   C8 rst_n / init_n: no owner; registered outputs take the no-request
//      decision (parked when park_mode)
//   G  generic consequences checked separately: grant one-hot or 0, a
//      grant (not a lock, not a park) goes to an effective requester whose
//      prior value is not above any other effective requester's
module DW_arb_dp_props #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                         parameter output_mode = 1) (
  input clk, rst_n, init_n, enable,
  input [n-1:0] request,
  input [n*((n > 1) ? $clog2(n) : 1)-1:0] prior,
  input [n-1:0] lock, mask,
  input parked, granted, locked,
  input [n-1:0] grant,
  input [((n > 1) ? $clog2(n) : 1)-1:0] grant_index
);
  localparam integer IW = (n > 1) ? $clog2(n) : 1;
  reg          init = 1'b1;
  reg          ov = 1'b0;                     // ghost owner exists (C2)
  reg [IW-1:0] oi = 0;                        // ghost owner index
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};   // C1

  // the current decision
  wire         dl = enable && ov && lock[oi];                   // C3
  reg          da, dp;                        // granted / parked
  reg [n-1:0]  dg;
  reg [IW-1:0] dx;
  reg [IW-1:0] best;
  integer k;
  always @* begin
    da = 0; dg = 0; dx = 0; best = 0; k = 0;
    if (dl) begin da = 1; dg = {{(n-1){1'b0}}, 1'b1} << oi; dx = oi; end
    else
      for (k = 0; k < n; k = k + 1)                             // C4
        if (req[k] && (!da || prior[k*IW +: IW] < best)) begin
          da = 1; best = prior[k*IW +: IW]; dg = {{(n-1){1'b0}}, 1'b1} << k; dx = k;
        end
    dp = !da && park_mode != 0;                                 // C5
    if (dp) begin dg = {{(n-1){1'b0}}, 1'b1} << park_index; dx = park_index; end  // C6
  end

  // the decision of the last edge (C7), reset to the no-request one (C8)
  reg          pa = 1'b0, pl = 1'b0, pp = (park_mode != 0);
  reg [n-1:0]  pg = (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
  reg [IW-1:0] px = (park_mode != 0) ? park_index : 0;
  reg [n-1:0]  preq = 0;
  reg [n*IW-1:0] ppri = 0;
  wire         ea = output_mode ? pa : da;
  wire         el = output_mode ? pl : dl;
  wire         ep = output_mode ? pp : dp;
  wire [n-1:0] eg = output_mode ? pg : dg;
  wire [IW-1:0] ex = output_mode ? px : dx;
  wire [n-1:0] ereq = output_mode ? preq : req;                 // requests behind the shown decision
  wire [n*IW-1:0] epri = output_mode ? ppri : prior;

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n || !init_n) begin                                // C8
      ov <= 1'b0; oi <= 0; preq <= 0; ppri <= 0;
      pa <= 1'b0; pl <= 1'b0; pp <= (park_mode != 0);
      pg <= (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
      px <= (park_mode != 0) ? park_index : 0;
    end else begin
      ov <= da; oi <= da ? dx : 0;                              // C2
      pa <= da; pl <= dl; pp <= dp; pg <= dg; px <= dx; preq <= req; ppri <= prior;
    end
  end

  integer w;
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
      if (granted && !locked) assert((grant & ereq) != 0);
      for (w = 0; w < n; w = w + 1) begin
        if (grant[w]) assert(grant_index == w);
        // G: no effective requester has a strictly lower prior value than
        // the winner, and none with an equal value has a lower index
        if (granted && !locked && ereq[w])
          assert(epri[w*IW +: IW] > epri[grant_index*IW +: IW] ||
                 (epri[w*IW +: IW] == epri[grant_index*IW +: IW] && w >= grant_index));
      end
    end
    // reachability of every mode
    cover(rst_n && init_n && locked && ereq[0] && !grant[0]);  // a lock beats requester 0
    cover(rst_n && init_n && granted && !locked && grant[n-1] && ereq[0]);  // priority beats index
    cover(rst_n && init_n && granted && !locked && grant[1] && ereq[n-1] &&
          epri[IW +: IW] == epri[(n-1)*IW +: IW]);           // a tie goes to the lower index
    if (park_mode != 0) cover(rst_n && init_n && parked);
    else                cover(rst_n && init_n && !granted && grant == 0);
  end
endmodule
