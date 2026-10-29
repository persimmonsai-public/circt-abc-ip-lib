// DW02_mult -- multiplier.  PRODUCT = A * B; TC = 1 treats both operands
// as two's complement, TC = 0 as unsigned.
module DW02_mult #(parameter A_width = 8, parameter B_width = 8) (
  input  [A_width-1:0]         A,
  input  [B_width-1:0]         B,
  input                        TC,
  output [A_width+B_width-1:0] PRODUCT
);
  localparam integer P = A_width + B_width;
  wire [P-1:0] a = {{B_width{TC & A[A_width-1]}}, A};
  wire [P-1:0] b = {{A_width{TC & B[B_width-1]}}, B};
  assign PRODUCT = a * b;     // truncated to P bits: exact for both modes
endmodule
