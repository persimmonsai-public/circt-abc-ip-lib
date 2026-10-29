// DW03_lfsr_updn -- LFSR up/down counter.
//   reset : asynchronous, active low -> count = 0
//   cen   : count enable, active high
//   updn  : 1 steps the LFSR forwards, 0 steps it backwards (exact inverse)
//   tercnt: counting up, 1 on the state whose next state is 0
//           ({1'b1, 0...0}); counting down, 1 on state 0. (The analogue of
//           DW03_updn_ctr's all-ones / zero.)
// Library-defined: the LFSR (cip_lfsr_next.v) and the terminal states.
// Interface: Synopsys's public DW03_lfsr_updn_inst.v.
module DW03_lfsr_updn #(parameter width = 8) (
  input              updn,
  input              cen,
  input              clk,
  input              reset,
  output [width-1:0] count,
  output             tercnt
);
  reg  [width-1:0] cnt;
  wire [width-1:0] nxt, prv;
  cip_lfsr_next #(.width(width)) u_step (.q(cnt), .up(nxt), .dn(prv));
  always @(posedge clk or negedge reset)
    if (!reset)   cnt <= {width{1'b0}};
    else if (cen) cnt <= updn ? nxt : prv;
  assign count  = cnt;
  assign tercnt = updn ? (cnt == {1'b1, {(width-1){1'b0}}}) : (cnt == {width{1'b0}});
endmodule
