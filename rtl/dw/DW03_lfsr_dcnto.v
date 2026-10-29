// DW03_lfsr_dcnto -- LFSR counter with a dynamic count-to flag.
//   As DW03_lfsr_scnto, with count_to an input:
//   reset : asynchronous, active low -> count = 0
//   load  : synchronous, active low  -> count = data (priority over cen)
//   cen   : count enable, active high
//   tercnt = (count == count_to), count_to an LFSR state; cen while tercnt
//     returns the counter to 0.
// Library-defined: the LFSR (cip_lfsr_next.v), count_to as a state value,
// the wrap to 0. Interface: Synopsys's public DW03_lfsr_dcnto_inst.v.
module DW03_lfsr_dcnto #(parameter width = 8) (
  input  [width-1:0] data,
  input  [width-1:0] count_to,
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
  wire tc = (cnt == count_to);
  always @(posedge clk or negedge reset)
    if (!reset)     cnt <= {width{1'b0}};
    else if (!load) cnt <= data;
    else if (cen)   cnt <= tc ? {width{1'b0}} : nxt;
  assign count  = cnt;
  assign tercnt = tc;
endmodule
