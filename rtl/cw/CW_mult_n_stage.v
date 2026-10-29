// CW_mult_n_stage -- pipelined multiplier (ChipWare interface).
//   Z = A * B (two's complement when TC = 1), registered stages - 1 times on
//   the rising edge of CLK (stages = 1 is combinational), no reset.
//   Z is wA + wB bits wide. ChipWare's public table lists wA + wB - 1,
//   which cannot hold the product; this library assumes the table means
//   the range [wA+wB-1:0] (the same as DW02_mult_n_stage).
// Like DW02_mult_<n>_stage with the stage count as a parameter. Native
// because there is no single DW module to wrap.
module CW_mult_n_stage #(parameter wA = 8, parameter wB = 8, parameter stages = 2) (
  input  [wA-1:0]    A,
  input  [wB-1:0]    B,
  input              TC,
  input              CLK,
  output [wA+wB-1:0] Z
);
  wire [wA+wB-1:0] p;
  DW02_mult #(wA, wB) u_mult (.A(A), .B(B), .TC(TC), .PRODUCT(p));
  cip_pipe_reg #(wA + wB, stages - 1, 0, 0) u_pipe (
    .clk(CLK), .rst_n(1'b1), .en(1'b1), .d(p), .q(Z));
endmodule
