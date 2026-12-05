// DW_lp_piped_fp_sum3 -- managed pipelined three-operand floating-point adder.
//   z, status as DW_fp_sum3 (ieee_compliance, arch_type).
// Pipeline: R = in_reg + (stages - 1) + out_reg registers managed as
// DW_lp_pipe_mgr (launch/accept_n flow control, bubble collapsing; see
// cip_lp_pipe.v and cip_lp_piped.v; R = 0 is combinational). z and status
// are valid while arrive = 1. no_pm = 1: no flow control (accept_n is
// ignored, the pipeline never stalls). rst_mode = 0: asynchronous, 1:
// synchronous rst_n. op_iso_mode is accepted and ignored.
// circt-abc does not retime by default: the registers sit after the logic.
module DW_lp_piped_fp_sum3 #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter arch_type = 0, parameter op_iso_mode = 0, parameter id_width = 8,
  parameter in_reg = 0, parameter stages = 4, parameter out_reg = 0, parameter no_pm = 1,
  parameter rst_mode = 0) (
  input                  clk,
  input                  rst_n,
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [sig_width+exp_width:0] c,
  input  [2:0]           rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]           status,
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
  localparam integer F = sig_width + exp_width + 1;
  wire [F-1:0] zc; wire [7:0] sc;
  DW_fp_sum3 #(sig_width, exp_width, ieee_compliance, arch_type) u_fp (
    .a(a), .b(b), .c(c), .rnd(rnd), .z(zc), .status(sc));
  cip_lp_piped #(F + 8, id_width, in_reg, stages, out_reg, rst_mode, no_pm) u_pipe (
    .clk(clk), .rst_n(rst_n), .d({sc, zc}), .q({status, z}),
    .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
endmodule
