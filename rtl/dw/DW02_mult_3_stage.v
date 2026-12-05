// DW02_mult_3_stage -- 3-stage pipelined multiplier.
//   PRODUCT = A * B (two's complement when TC = 1), registered 3 - 1 = 2
//   times on the rising edge of CLK: the product of the operands applied
//   before edge t appears after edge t + 1. No reset, no enable (the
//   interface has neither).
// Architecture: combinational DW02_mult, then 2 output register(s);
// circt-abc does not retime by default, so they are not spread through the array.
module DW02_mult_3_stage #(parameter A_width = 8, parameter B_width = 8) (
  input  [A_width-1:0]         A,
  input  [B_width-1:0]         B,
  input                        TC,
  input                        CLK,
  output [A_width+B_width-1:0] PRODUCT
);
  wire [A_width+B_width-1:0] p;
  DW02_mult #(A_width, B_width) u_mult (.A(A), .B(B), .TC(TC), .PRODUCT(p));
  cip_pipe_reg #(A_width + B_width, 2, 0, 0) u_pipe (
    .clk(CLK), .rst_n(1'b1), .en(1'b1), .d(p), .q(PRODUCT));
endmodule
