// DW02_prod_sum1 -- multiply and add.
//   SUM = A * B + C mod 2^SUM_width. TC = 1 treats A and B as two's
//   complement and sign-extends the product; C is SUM_width bits wide, so
//   its signedness does not matter mod 2^SUM_width.
module DW02_prod_sum1 #(parameter A_width = 5, parameter B_width = 5,
                        parameter SUM_width = 11) (
  input  [A_width-1:0]   A,
  input  [B_width-1:0]   B,
  input  [SUM_width-1:0] C,
  input                  TC,
  output [SUM_width-1:0] SUM
);
  localparam integer P  = A_width + B_width;
  localparam integer XW = (SUM_width > P) ? SUM_width : P;
  wire [P-1:0] p;
  DW02_mult #(A_width, B_width) u_mult (.A(A), .B(B), .TC(TC), .PRODUCT(p));
  wire [XW:0] px = {{(XW-P+1){TC & p[P-1]}}, p};
  wire [XW:0] s  = px + C;
  assign SUM = s[SUM_width-1:0];
endmodule
