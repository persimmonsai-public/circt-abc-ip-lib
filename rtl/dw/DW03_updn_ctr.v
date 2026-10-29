// DW03_updn_ctr -- up/down counter with load.
//   reset  : asynchronous, active low -> count = 0
//   load   : synchronous, active low  -> count = data (priority over cen)
//   cen    : count enable, active high
//   up_dn  : 1 counts up, 0 counts down (wrapping)
//   tercnt : 1 when count is all ones counting up, or zero counting down
// Polarities follow common usage; the datasheet is not public
// (doc/compatibility.md).
module DW03_updn_ctr #(parameter width = 8) (
  input  [width-1:0] data,
  input              up_dn,
  input              load,
  input              cen,
  input              clk,
  input              reset,
  output [width-1:0] count,
  output             tercnt
);
  reg [width-1:0] cnt;
  always @(posedge clk or negedge reset)
    if (!reset)     cnt <= {width{1'b0}};
    else if (!load) cnt <= data;
    else if (cen)   cnt <= up_dn ? cnt + 1'b1 : cnt - 1'b1;
  assign count  = cnt;
  assign tercnt = up_dn ? (&cnt) : ~(|cnt);
endmodule
