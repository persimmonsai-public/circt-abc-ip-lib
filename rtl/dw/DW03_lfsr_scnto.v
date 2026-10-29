// DW03_lfsr_scnto -- LFSR counter with a static count-to flag.
//   reset : asynchronous, active low -> count = 0
//   load  : synchronous, active low  -> count = data (priority over cen)
//   cen   : count enable, active high
//   tercnt = (count == count_to). count_to is an LFSR *state*, compared
//     directly (not a number of steps). When cen is high while tercnt is
//     high, the counter returns to 0 instead of stepping, so it divides by
//     (steps from 0 to count_to) + 1.
// Library-defined: the LFSR (cip_lfsr_next.v), count_to as a state value,
// and the wrap to 0. Interface: Synopsys's public DW03_lfsr_scnto_inst.v.
module DW03_lfsr_scnto #(parameter width = 8, parameter count_to = 8) (
  input  [width-1:0] data,
  input              load,
  input              cen,
  input              clk,
  input              reset,
  output [width-1:0] count,
  output             tercnt
);
  reg  [width-1:0] cnt;
  wire [width-1:0] nxt, prv;
  cip_lfsr_next #(.width(width)) u_step (.q(cnt), .up(nxt), .dn(prv));
  wire tc = (cnt == count_to[width-1:0]);
  always @(posedge clk or negedge reset)
    if (!reset)     cnt <= {width{1'b0}};
    else if (!load) cnt <= data;
    else if (cen)   cnt <= tc ? {width{1'b0}} : nxt;
  assign count  = cnt;
  assign tercnt = tc;
endmodule
