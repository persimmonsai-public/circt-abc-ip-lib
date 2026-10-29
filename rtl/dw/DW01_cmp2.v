// DW01_cmp2 -- two-function comparator.
//   LEQ = 0: LT_LE = (A <  B), GE_GT = (A >= B)
//   LEQ = 1: LT_LE = (A <= B), GE_GT = (A >  B)
//   TC  = 1 compares as two's complement, 0 as unsigned.
module DW01_cmp2 #(parameter width = 8) (
  input  [width-1:0] A,
  input  [width-1:0] B,
  input              LEQ,
  input              TC,
  output             LT_LE,
  output             GE_GT
);
  wire lt = TC ? ($signed(A) < $signed(B)) : (A < B);
  assign LT_LE = lt | (LEQ & (A == B));
  assign GE_GT = ~LT_LE;
endmodule
