// DW_lp_piped_prod_sum -- managed pipelined sum of products.
//   sum as DW02_prod_sum: the num_inputs products a_i * b_i (two's
//   complement when tc_mode = 1), added mod 2^sum_width.
// Pipeline: R = in_reg + (stages - 1) + out_reg registers managed as
// DW_lp_pipe_mgr (launch/accept_n flow control, bubble collapsing; see
// cip_lp_pipe.v and cip_lp_piped.v; R = 0 is combinational). The result
// outputs are valid while arrive = 1. rst_mode = 0: asynchronous, 1:
// synchronous rst_n. op_iso_mode is accepted and ignored.
// circt-abc does not retime by default: the registers sit after the logic.
module DW_lp_piped_prod_sum #(parameter a_width = 8, parameter b_width = 8, parameter num_inputs = 2,
                              parameter sum_width = 17, parameter id_width = 8, parameter in_reg = 0,
                              parameter stages = 2, parameter out_reg = 0, parameter tc_mode = 0,
                              parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input                  clk,
  input                  rst_n,
  input  [a_width*num_inputs-1:0] a,
  input  [b_width*num_inputs-1:0] b,
  output [sum_width-1:0] sum,
  input                  launch,
  input  [id_width-1:0]  launch_id,
  output                 pipe_full,
  output                 pipe_ovf,
  input                  accept_n,
  output                 arrive,
  output [id_width-1:0]  arrive_id,
  output                 push_out_n,
  output [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0]
                         pipe_census
);
  wire [sum_width-1:0] s;
  DW02_prod_sum #(a_width, b_width, num_inputs, sum_width) u_ps (
    .A(a), .B(b), .TC(tc_mode != 0), .SUM(s));
  cip_lp_piped #(sum_width, id_width, in_reg, stages, out_reg, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .d(s), .q(sum),
    .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
endmodule
