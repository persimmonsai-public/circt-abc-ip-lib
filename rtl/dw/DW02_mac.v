// DW02_mac -- multiplier-accumulator.  MAC = A * B + C (mod 2^(A+B width));
// TC = 1 treats A, B and C as two's complement.
module DW02_mac #(parameter A_width = 8, parameter B_width = 8) (
  input  [A_width-1:0]         A,
  input  [B_width-1:0]         B,
  input  [A_width+B_width-1:0] C,
  input                        TC,
  output [A_width+B_width-1:0] MAC
);
  localparam integer P = A_width + B_width;
  wire [P-1:0] a = {{B_width{TC & A[A_width-1]}}, A};
  wire [P-1:0] b = {{A_width{TC & B[B_width-1]}}, B};
  assign MAC = a * b + C;
endmodule
