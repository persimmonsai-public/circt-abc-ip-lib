// DW01_inc -- incrementer.  SUM = A + 1 (mod 2^width)
module DW01_inc #(parameter width = 8) (
  input  [width-1:0] A,
  output [width-1:0] SUM
);
  assign SUM = A + 1'b1;
endmodule
