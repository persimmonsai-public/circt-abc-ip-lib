// DW_arb_fcfs -- arbiter, first come first served.
//   Effective requests: req = enable ? request & ~mask : 0
//   (enable = 0 withdraws every request and lock; mask = 1 masks).
//   Owner: the requester granted by the previous decision (registered).
//   Decision, every cycle:
//     locked  = the owner exists and its lock bit is 1 (enable = 1): the
//               owner keeps the grant, whatever the requests
//     else    the owner keeps the grant while its effective request stays
//             high; otherwise the oldest effective request wins. A request's
//             age starts in the cycle it rises (or is unmasked); requests
//             that start in the same cycle are ordered by index (lowest
//             first). A request that drops loses its place.
//     nothing granted: park_mode = 1 -> grant = 1 << park_index, parked = 1;
//                      park_mode = 0 -> grant = 0
//     granted = a requester (not a park) holds the grant
//     grant_index = binary index of grant (0 when grant = 0)
//   output_mode 1: the outputs are registered (the decision of the last
//   clock edge); 0: the outputs are the current decision (combinational).
//   rst_n asynchronous, init_n synchronous, both active low: no owner;
//   registered outputs take the no-request decision (parked when park_mode).
// Library-defined: the age and hold rules, lock/mask/enable/park semantics and the
// output timing (no public datasheet). Interface: Synopsys's public
// DW_arb_fcfs_inst.v / _inst.vhd.
module DW_arb_fcfs #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                   parameter output_mode = 1) (
  input                                clk,
  input                                rst_n,
  input                                init_n,
  input                                enable,
  input  [n-1:0]                       request,
  input  [n-1:0]                       lock,
  input  [n-1:0]                       mask,
  output                               parked,
  output                               granted,
  output                               locked,
  output [n-1:0]                       grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index
);
  localparam integer IW = (n > 1) ? $clog2(n) : 1;
  localparam [n-1:0]  PK   = {{(n-1){1'b0}}, 1'b1} << park_index;
  localparam [0:0]    RPRK = (park_mode != 0);
  localparam [n-1:0]  RG   = RPRK ? PK : {n{1'b0}};
  localparam [IW-1:0] RIX  = RPRK ? park_index : 0;
  reg  [n-1:0] own;
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};
  wire         lk  = enable & (|(own & lock));
  // older[i*n+j]: i's request is older than j's (meaningful while both
  // were requesting last cycle); pend: last cycle's effective requests
  reg  [n*n-1:0] older;
  reg  [n-1:0]   pend;
  wire [n-1:0]   newr = req & ~pend;
  reg  [n*n-1:0] oe;                             // order including newcomers
  reg  [n-1:0]   win;
  integer a, c;
  always @* begin
    for (a = 0; a < n; a = a + 1)
      for (c = 0; c < n; c = c + 1)
        oe[a*n+c] = (a == c) ? 1'b0
                  : (!newr[a] && !newr[c]) ? older[a*n+c]
                  : (!newr[a] &&  newr[c]) ? 1'b1
                  : ( newr[a] && !newr[c]) ? 1'b0
                  : (a < c);
    for (a = 0; a < n; a = a + 1) begin
      win[a] = req[a];
      for (c = 0; c < n; c = c + 1)
        if (c != a && req[c] && !oe[a*n+c]) win[a] = 1'b0;
    end
  end
  wire [n-1:0] sel = (|(own & req)) ? own : win;
  wire [n-1:0] ng  = lk ? own : sel;
  wire         any = |ng;
  wire         prk = RPRK & ~any;
  wire [n-1:0] g_d = prk ? PK : ng;
  reg  [IW-1:0] ix_d;
  integer i;
  always @* begin
    ix_d = {IW{1'b0}};
    for (i = 0; i < n; i = i + 1) if (g_d[i]) ix_d = i;
  end
  reg [n-1:0] g_q; reg [IW-1:0] ix_q; reg prk_q, any_q, lk_q;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      own <= {n{1'b0}}; older <= {n*n{1'b0}}; pend <= {n{1'b0}}; g_q <= RG; ix_q <= RIX; prk_q <= RPRK; any_q <= 1'b0; lk_q <= 1'b0;
    end else if (!init_n) begin
      own <= {n{1'b0}}; older <= {n*n{1'b0}}; pend <= {n{1'b0}}; g_q <= RG; ix_q <= RIX; prk_q <= RPRK; any_q <= 1'b0; lk_q <= 1'b0;
    end else begin
      own <= ng; older <= oe; pend <= req; g_q <= g_d; ix_q <= ix_d; prk_q <= prk; any_q <= any; lk_q <= lk;
    end
  wire om = (output_mode != 0);
  assign grant       = om ? g_q   : g_d;
  assign grant_index = om ? ix_q  : ix_d;
  assign parked      = om ? prk_q : prk;
  assign granted     = om ? any_q : any;
  assign locked      = om ? lk_q  : lk;
endmodule
