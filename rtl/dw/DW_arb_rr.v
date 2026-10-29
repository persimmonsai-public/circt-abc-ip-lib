// DW_arb_rr -- round-robin arbiter.
//   Effective requests: req = enable ? request & ~mask : 0 (mask = 1 masks).
//   Every cycle the first effective request after the last granted index
//   (wrapping) wins; the last granted index starts at n-1 (so requester 0
//   goes first) and moves to every new grant. A requester that keeps
//   requesting is therefore granted again only after the others had a turn.
//   granted = some requester is granted; grant = one-hot.
//   grant_index (index_mode, from chisel-chipware's CW_arbiter_rr table):
//     0, 1: granted position + 1, 0 when nothing is granted (index_mode 0's
//           port is ceil(log2(n)) bits, so n itself wraps to 0)
//     2:    granted position, 0 when nothing is granted
//     3:    granted position, all ones when nothing is granted
//   Port width ceil(log2(n + index_mode % 2)), from the public template.
//   output_mode 1: outputs registered (the decision of the last clock edge);
//   0: outputs are the current decision.
//   rst_n asynchronous, init_n synchronous, both active low: pointer back to
//   n-1, registered outputs to "nothing granted".
// Library-defined: rotation rule, enable/mask semantics, output timing.
// Interface: Synopsys's public DW_arb_rr_inst.v / _inst.vhd.
module DW_arb_rr #(parameter n = 4, parameter output_mode = 1, parameter index_mode = 0) (
  input                clk,
  input                rst_n,
  input                init_n,
  input                enable,
  input  [n-1:0]       request,
  input  [n-1:0]       mask,
  output               granted,
  output [n-1:0]       grant,
  output [$clog2(n + (index_mode % 2))-1:0] grant_index
);
  localparam integer IW = $clog2(n + (index_mode % 2));
  localparam integer PW = (n > 1) ? $clog2(n) : 1;
  localparam [IW-1:0] NONE = (index_mode == 3) ? {IW{1'b1}} : {IW{1'b0}};
  wire [n-1:0] req = enable ? (request & ~mask) : {n{1'b0}};
  reg  [PW-1:0] last;
  reg  [n-1:0]  sel;
  reg           hit;
  reg  [PW-1:0] pos;
  integer j;
  always @* begin
    sel = {n{1'b0}}; hit = 1'b0; pos = {PW{1'b0}};
    for (j = 0; j < n; j = j + 1)
      if (!hit && req[j] && j > last) begin sel[j] = 1'b1; hit = 1'b1; pos = j; end
    for (j = 0; j < n; j = j + 1)
      if (!hit && req[j]) begin sel[j] = 1'b1; hit = 1'b1; pos = j; end
  end
  wire [IW-1:0] ix_d = !hit ? NONE
                     : (index_mode >= 2) ? pos
                     : pos + 1'b1;
  reg [n-1:0] g_q; reg [IW-1:0] ix_q; reg any_q;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      last <= n - 1; g_q <= {n{1'b0}}; ix_q <= NONE; any_q <= 1'b0;
    end else if (!init_n) begin
      last <= n - 1; g_q <= {n{1'b0}}; ix_q <= NONE; any_q <= 1'b0;
    end else begin
      if (hit) last <= pos;
      g_q <= sel; ix_q <= ix_d; any_q <= hit;
    end
  wire om = (output_mode != 0);
  assign grant       = om ? g_q   : sel;
  assign grant_index = om ? ix_q  : ix_d;
  assign granted     = om ? any_q : hit;
endmodule
