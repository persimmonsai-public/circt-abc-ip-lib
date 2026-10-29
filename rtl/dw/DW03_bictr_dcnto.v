// DW03_bictr_dcnto -- up/down counter with a dynamic count-to flag.
//   Same controls as DW03_updn_ctr / DW03_bictr_scnto:
//   reset : asynchronous, active low -> count = 0
//   load  : synchronous, active low  -> count = data (priority over cen)
//   cen   : count enable; up_dn = 1 counts up, 0 down (wrapping)
//   tercnt = (count == count_to); the counter does not stop or wrap there.
// Polarities are library-defined (as for DW03_bictr_scnto). Interface:
// Synopsys's public DW03_bictr_dcnto_inst.v.
module DW03_bictr_dcnto #(parameter width = 8) (
  input  [width-1:0] data,
  input  [width-1:0] count_to,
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
  assign tercnt = (cnt == count_to);
endmodule
