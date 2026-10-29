// Port-level properties of DW_arb_fcfs (flow/formal.py), from the
// contract in rtl/dw/DW_arb_fcfs.v's header, doc/families/code.md
// ("Arbiters") and doc/ip/DW_arb_fcfs.md. Only ghost state rebuilt from the
// ports; nothing here reads the implementation.
//   C1 effective requests req = enable ? request & ~mask : 0
//   C2 owner = the requester granted by the previous decision (a park is
//      not an owner)
//   C3 lock: owner exists, enable = 1 and lock[owner] = 1 -> the owner keeps
//      the grant whatever the requests or masks; locked = 1
//   C4 otherwise the owner keeps the grant while its effective request is
//      high
//   C5 otherwise the oldest effective request wins. Age starts in the cycle
//      the effective request rises (or is unmasked); same-cycle arrivals
//      are ordered by index (lowest first); a request that drops (or is
//      masked, or enable = 0) loses its place.
//      Ghost: the arrival order of the waiting requests (pairwise)
//   C6 nothing granted: park_mode 1 -> grant = 1 << park_index, parked = 1;
//      park_mode 0 -> grant = 0, parked = 0; granted = a requester holds
//      the grant (not a park)
//   C7 grant_index = binary index of grant (granted or parked), 0 otherwise
//   C8 output_mode 1: the outputs show the decision of the last clock edge;
//      0: the current decision
//   C9 rst_n / init_n: no owner, ages cleared; registered outputs take the
//      no-request decision (parked when park_mode)
//   G  generic consequences checked separately: grant one-hot or 0, a
//      grant (not a lock) goes to an effective requester
//   F  bounded overtaking (follows from C4/C5, checked separately and from
//      the outputs alone): while a request stays up and waits, at most n-1
//      new owners are granted before it
module DW_arb_fcfs_props #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                           parameter output_mode = 1) (
  input clk, rst_n, init_n, enable,
  input [n-1:0] request, lock, mask,
  input parked, granted, locked,
  input [n-1:0] grant,
  input [((n > 1) ? $clog2(n) : 1)-1:0] grant_index
);
  localparam integer IW = (n > 1) ? $clog2(n) : 1;
  localparam integer RW = $clog2(n + 1);
  reg          init = 1'b1;
  reg          ov = 1'b0;                     // ghost owner exists (C2)
  reg [IW-1:0] oi = 0;                        // ghost owner index
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};   // C1

  // C5 ghost arrival order: inq[i] = i's effective request was up last
  // cycle (it holds a place); bef[i*n+j] = i arrived before j (both
  // holding places). nbef = the order this cycle, with the new arrivals
  // placed after every waiting request and among themselves by index
  reg [n-1:0]   inq = 0;
  reg [n*n-1:0] bef = 0;
  reg [n*n-1:0] nbef;
  reg [n-1:0]   oldest;                       // older than every other request
  integer i, j;
  always @* begin
    nbef = 0;
    for (i = 0; i < n; i = i + 1)
      for (j = 0; j < n; j = j + 1)
        if (i != j && req[i] && req[j])
          nbef[i*n+j] = (inq[i] && inq[j]) ? bef[i*n+j]       // both waiting: kept
                      : (inq[i] != inq[j]) ? inq[i]           // the waiting one first
                      : (i < j);                              // same cycle: by index
    for (i = 0; i < n; i = i + 1) begin
      oldest[i] = req[i];
      for (j = 0; j < n; j = j + 1)
        if (j != i && req[j] && !nbef[i*n+j]) oldest[i] = 1'b0;
    end
  end

  // the current decision
  wire         dl = enable && ov && lock[oi];                   // C3
  wire         dh = !dl && ov && req[oi];                       // C4
  reg          da, dp;                        // granted / parked
  reg [n-1:0]  dg;
  reg [IW-1:0] dx;
  integer k;
  always @* begin
    da = 0; dg = 0; dx = 0; k = 0;
    if (dl || dh) begin da = 1; dg = {{(n-1){1'b0}}, 1'b1} << oi; dx = oi; end
    else
      for (k = 0; k < n; k = k + 1)                             // C5: the oldest
        if (oldest[k]) begin da = 1; dg = {{(n-1){1'b0}}, 1'b1} << k; dx = k; end
    dp = !da && park_mode != 0;                                 // C6
    if (dp) begin dg = {{(n-1){1'b0}}, 1'b1} << park_index; dx = park_index; end  // C7
  end

  // the decision of the last edge (C8), reset to the no-request one (C9)
  reg          pa = 1'b0, pl = 1'b0, pp = (park_mode != 0);
  reg [n-1:0]  pg = (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
  reg [IW-1:0] px = (park_mode != 0) ? park_index : 0;
  reg [n-1:0]  preq = 0;
  wire         ea = output_mode ? pa : da;
  wire         el = output_mode ? pl : dl;
  wire         ep = output_mode ? pp : dp;
  wire [n-1:0] eg = output_mode ? pg : dg;
  wire [IW-1:0] ex = output_mode ? px : dx;
  wire [n-1:0] ereq = output_mode ? preq : req;                 // requests behind the shown decision

  // F, from the outputs only: the owner of the shown decision is the
  // grant shown one cycle earlier (cleared by reset / init); a new owner is
  // a grant to anyone else
  reg          og = 1'b0;                     // previous shown granted
  reg [n-1:0]  ogr = 0;                       // previous shown grant
  wire         newown = granted && !(og && ogr == grant);
  reg [RW-1:0] pass_c [0:n-1];
  integer w;
  initial for (w = 0; w < n; w = w + 1) pass_c[w] = 0;

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n || !init_n) begin                                // C9
      ov <= 1'b0; oi <= 0; preq <= 0; inq <= 0; bef <= 0;
      pa <= 1'b0; pl <= 1'b0; pp <= (park_mode != 0);
      pg <= (park_mode != 0) ? ({{(n-1){1'b0}}, 1'b1} << park_index) : 0;
      px <= (park_mode != 0) ? park_index : 0;
      og <= 1'b0; ogr <= 0;
      for (w = 0; w < n; w = w + 1) pass_c[w] <= 0;
    end else begin
      ov <= da; oi <= da ? dx : 0;                              // C2
      pa <= da; pl <= dl; pp <= dp; pg <= dg; px <= dx; preq <= req;
      inq <= req; bef <= nbef;
      og <= granted; ogr <= grant;
      for (w = 0; w < n; w = w + 1)
        pass_c[w] <= !(ereq[w] && !grant[w]) ? 0 : pass_c[w] + newown;
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);
    if (!init && rst_n) begin
      assert(grant == eg);                                      // C3, C4, C5, C6, C8
      assert(granted == ea);                                    // C6
      assert(parked == ep);                                     // C6
      assert(locked == el);                                     // C3
      assert(grant_index == ex);                                // C7
      // G
      assert((grant & (grant - 1'b1)) == 0);
      assert(!(parked && granted));
      assert((granted || parked) == (grant != 0));
      if (parked) assert(grant == ({{(n-1){1'b0}}, 1'b1} << park_index));
      if (locked) assert(granted);
      if (granted && !locked) assert((grant & ereq) != 0);
      for (w = 0; w < n; w = w + 1) begin
        if (grant[w]) assert(grant_index == w);
        assert(pass_c[w] < n);                                  // F
      end
    end
    // reachability of every mode
    cover(rst_n && init_n && locked && ereq[0] && !grant[0]);  // a lock beats a request
    cover(rst_n && init_n && granted && !locked && grant[n-1] && ereq[0]);  // age beats index
    cover(rst_n && init_n && !locked && og && ogr == grant && granted && ereq[0] && !grant[0]);  // hold
    cover(rst_n && init_n && pass_c[n-1] == n - 1);             // F is tight
    if (park_mode != 0) cover(rst_n && init_n && parked);
    else                cover(rst_n && init_n && !granted && grant == 0);
  end
endmodule
