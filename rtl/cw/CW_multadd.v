// CW_multadd -- multiply and add, ChipWare interface (no DesignWare
// equivalent with these ports; DW02_prod_sum1 has a single C/SUM width).
//   Z = A * B + C mod 2^wZ. TC = 1: A, B and C are two's complement and
//   each is sign-extended; TC = 0: all unsigned (zero-extended).
module CW_multadd #(parameter wA = 8, parameter wB = 8, parameter wC = 16,
                    parameter wZ = 16) (
  input  [wA-1:0] A,
  input  [wB-1:0] B,
  input  [wC-1:0] C,
  input           TC,
  output [wZ-1:0] Z
);
  localparam integer P  = wA + wB;
  localparam integer XW = (wZ > P) ? ((wZ > wC) ? wZ : wC) : ((P > wC) ? P : wC);
  wire [P-1:0] p;
  DW02_mult #(wA, wB) u_mult (.A(A), .B(B), .TC(TC), .PRODUCT(p));
  wire [XW:0] px = {{(XW-P+1){TC & p[P-1]}}, p};
  wire [XW:0] cx = {{(XW-wC+1){TC & C[wC-1]}}, C};
  wire [XW:0] s  = px + cx;
  assign Z = s[wZ-1:0];
endmodule
