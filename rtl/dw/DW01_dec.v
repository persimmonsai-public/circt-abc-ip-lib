// DW01_dec -- decrementer.  SUM = A - 1 (mod 2^width)
module DW01_dec #(parameter width = 8) (
  input  [width-1:0] A,
  output [width-1:0] SUM
);
  assign SUM = A - 1'b1;
endmodule
