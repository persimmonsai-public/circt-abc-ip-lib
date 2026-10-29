// DW03_bictr_scnto -- up/down counter with a static count-to flag.
//   Same controls as DW03_updn_ctr; tercnt = (count == count_to).
module DW03_bictr_scnto #(parameter width = 8, parameter count_to = 8) (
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
  assign tercnt = (cnt == count_to[width-1:0]);
endmodule
