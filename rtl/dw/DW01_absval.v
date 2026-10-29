// DW01_absval -- two's-complement absolute value.
//   ABSVAL = |A|; the most negative value maps to itself (its magnitude
//   does not fit in width bits).
module DW01_absval #(parameter width = 8) (
  input  [width-1:0] A,
  output [width-1:0] ABSVAL
);
  assign ABSVAL = A[width-1] ? (~A + 1'b1) : A;
endmodule
