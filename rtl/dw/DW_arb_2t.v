// DW_arb_2t -- two-tier arbiter: priority first (prior[i*p_width +: p_width],
// the lowest value wins), then round robin among the requesters that tie.
//   Effective requests: req = enable ? request & ~mask : 0
//   (enable = 0 withdraws every request and lock; mask = 1 masks).
//   Owner: the requester granted by the previous decision (registered).
//   Decision, every cycle:
//     locked  = the owner exists and its lock bit is 1 (enable = 1): the
//               owner keeps the grant, whatever the requests
//     else    among the effective requests with the lowest prior value, the
//             first one after the last granted index (wrapping) wins. The
//             last granted index starts at n-1 (so 0 goes first) and
//             moves to every new owner.
//     nothing granted: park_mode = 1 -> grant = 1 << park_index, parked = 1;
//                      park_mode = 0 -> grant = 0
//     granted = a requester (not a park) holds the grant
//     grant_index = binary index of grant (0 when grant = 0)
//   output_mode 1: the outputs are registered (the decision of the last
//   clock edge); 0: the outputs are the current decision (combinational).
//   rst_n asynchronous, init_n synchronous, both active low: no owner;
//   registered outputs take the no-request decision (parked when park_mode).
// Library-defined: priority encoding (low value wins), the round robin, lock/mask/enable/park semantics and the
// output timing (no public datasheet). Interface: Synopsys's public
// DW_arb_2t_inst.v / _inst.vhd.
module DW_arb_2t #(parameter n = 4, parameter p_width = 2, parameter park_mode = 1, parameter park_index = 0,
                   parameter output_mode = 1) (
  input                                clk,
  input                                rst_n,
  input                                init_n,
  input                                enable,
  input  [n-1:0]                       request,
  input  [n*p_width-1:0]               prior,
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
  reg  [IW-1:0] last;                              // last granted index
  reg  [n-1:0]  sel, tier;
  reg  [p_width-1:0] best;
  reg           found, hit;
  integer j;
  always @* begin
    best = {p_width{1'b0}}; found = 1'b0;
    for (j = 0; j < n; j = j + 1)
      if (req[j] && (!found || prior[j*p_width +: p_width] < best)) begin
        best = prior[j*p_width +: p_width]; found = 1'b1;
      end
    for (j = 0; j < n; j = j + 1)
      tier[j] = req[j] && (prior[j*p_width +: p_width] == best);
    // first tier member above `last`, else the first one from 0
    sel = {n{1'b0}}; hit = 1'b0;
    for (j = 0; j < n; j = j + 1)
      if (!hit && tier[j] && j > last) begin sel[j] = 1'b1; hit = 1'b1; end
    for (j = 0; j < n; j = j + 1)
      if (!hit && tier[j]) begin sel[j] = 1'b1; hit = 1'b1; end
  end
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
  reg [IW-1:0] ix_ng;
  always @* begin
    ix_ng = {IW{1'b0}};
    for (i = 0; i < n; i = i + 1) if (ng[i]) ix_ng = i;
  end
  reg [n-1:0] g_q; reg [IW-1:0] ix_q; reg prk_q, any_q, lk_q;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      own <= {n{1'b0}}; last <= n - 1; g_q <= RG; ix_q <= RIX; prk_q <= RPRK; any_q <= 1'b0; lk_q <= 1'b0;
    end else if (!init_n) begin
      own <= {n{1'b0}}; last <= n - 1; g_q <= RG; ix_q <= RIX; prk_q <= RPRK; any_q <= 1'b0; lk_q <= 1'b0;
    end else begin
      own <= ng; if (any) last <= ix_ng; g_q <= g_d; ix_q <= ix_d; prk_q <= prk; any_q <= any; lk_q <= lk;
    end
  wire om = (output_mode != 0);
  assign grant       = om ? g_q   : g_d;
  assign grant_index = om ? ix_q  : ix_d;
  assign parked      = om ? prk_q : prk;
  assign granted     = om ? any_q : any;
  assign locked      = om ? lk_q  : lk;
endmodule
