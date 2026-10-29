// DW01_cmp6 -- six-function comparator.
//   TC = 1 compares as two's complement, 0 as unsigned.
module DW01_cmp6 #(parameter width = 8) (
  input  [width-1:0] A,
  input  [width-1:0] B,
  input              TC,
  output             LT,
  output             GT,
  output             EQ,
  output             LE,
  output             GE,
  output             NE
);
  wire lt = TC ? ($signed(A) < $signed(B)) : (A < B);
  assign EQ = (A == B);
  assign NE = ~EQ;
  assign LT = lt;
  assign GE = ~lt;
  assign GT = ~lt & ~EQ;
  assign LE = lt | EQ;
endmodule
