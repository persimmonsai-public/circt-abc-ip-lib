// DW01_sub -- subtractor with borrow in/out.
//   {CO, DIFF} = A - B - CI   (CI is borrow-in, CO is borrow-out, both
//   active high: CO = 1 exactly when A < B + CI as unsigned numbers)
module DW01_sub #(parameter width = 8) (
  input  [width-1:0] A,
  input  [width-1:0] B,
  input              CI,
  output [width-1:0] DIFF,
  output             CO
);
  assign {CO, DIFF} = {1'b0, A} - {1'b0, B} - {{width{1'b0}}, CI};
endmodule
