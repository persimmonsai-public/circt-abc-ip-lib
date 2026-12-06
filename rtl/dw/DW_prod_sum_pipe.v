// DW_prod_sum_pipe -- stallable pipelined sum of products.
//   sum = sum over i of a_i * b_i (DW02_prod_sum; word i is
//   a[i*a_width +: a_width]; two's complement when tc = 1), mod
//   2^sum_width, valid num_stages - 1 enabled clock edges later.
//   stall_mode, rst_mode, op_iso_mode: as DW_mult_pipe.
// Architecture: combinational DW02_prod_sum, then num_stages - 1 output
// registers (circt-abc does not retime by default).
module DW_prod_sum_pipe #(parameter a_width = 2, parameter b_width = 2,
                          parameter num_inputs = 2, parameter sum_width = 4,
                          parameter num_stages = 2, parameter stall_mode = 1,
                          parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input                           clk,
  input                           rst_n,
  input                           en,
  input                           tc,
  input  [a_width*num_inputs-1:0] a,
  input  [b_width*num_inputs-1:0] b,
  output [sum_width-1:0]          sum
);
  wire [sum_width-1:0] s;
  DW02_prod_sum #(a_width, b_width, num_inputs, sum_width) u_ps (
    .A(a), .B(b), .TC(tc), .SUM(s));
  cip_pipe_reg #(sum_width, num_stages - 1, stall_mode, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .en(en), .d(s), .q(sum));
endmodule
