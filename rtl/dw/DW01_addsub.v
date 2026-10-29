// DW01_addsub -- adder/subtractor.
//   ADD_SUB = 0: {CO, SUM} = A + B + CI   (CO carry-out)
//   ADD_SUB = 1: {CO, SUM} = A - B - CI   (CI borrow-in, CO borrow-out)
// One adder: subtraction is A + ~B + 1 - CI, carry inverted back to a borrow.
module DW01_addsub #(parameter width = 8) (
  input  [width-1:0] A,
  input  [width-1:0] B,
  input              CI,
  input              ADD_SUB,
  output [width-1:0] SUM,
  output             CO
);
  wire [width-1:0] b_op = ADD_SUB ? ~B : B;
  wire             c_in = ADD_SUB ? ~CI : CI;
  wire             c_out;
  assign {c_out, SUM} = {1'b0, A} + {1'b0, b_op} + {{width{1'b0}}, c_in};
  assign CO = c_out ^ ADD_SUB;
endmodule
