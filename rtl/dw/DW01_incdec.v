// DW01_incdec -- incrementer/decrementer.
//   INC_DEC = 0: SUM = A + 1;  INC_DEC = 1: SUM = A - 1  (mod 2^width)
module DW01_incdec #(parameter width = 8) (
  input  [width-1:0] A,
  input              INC_DEC,
  output [width-1:0] SUM
);
  assign SUM = A + (INC_DEC ? {width{1'b1}} : {{(width-1){1'b0}}, 1'b1});
endmodule
