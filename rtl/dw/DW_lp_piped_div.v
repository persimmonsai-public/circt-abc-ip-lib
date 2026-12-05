// DW_lp_piped_div -- managed pipelined divider.
//   quotient, remainder, div_by_0 as DW_div (tc_mode, rem_mode).
// Pipeline: R = in_reg + (stages - 1) + out_reg registers managed as
// DW_lp_pipe_mgr (launch/accept_n flow control, bubble collapsing; see
// cip_lp_pipe.v and cip_lp_piped.v; R = 0 is combinational). The result
// outputs are valid while arrive = 1. rst_mode = 0: asynchronous, 1:
// synchronous rst_n. op_iso_mode is accepted and ignored.
// circt-abc does not retime by default: the registers sit after the logic.
module DW_lp_piped_div #(parameter a_width = 8, parameter b_width = 8, parameter id_width = 8,
                         parameter in_reg = 0, parameter stages = 2, parameter out_reg = 0,
                         parameter tc_mode = 0, parameter rst_mode = 0, parameter rem_mode = 1,
                         parameter op_iso_mode = 0) (
  input                  clk,
  input                  rst_n,
  input  [a_width-1:0]   a,
  input  [b_width-1:0]   b,
  output [a_width-1:0]   quotient,
  output [b_width-1:0]   remainder,
  output                 div_by_0,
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
  localparam integer W = a_width + b_width + 1;
  wire [a_width-1:0] q; wire [b_width-1:0] r; wire z;
  DW_div #(a_width, b_width, tc_mode, rem_mode) u_div (
    .a(a), .b(b), .quotient(q), .remainder(r), .divide_by_0(z));
  cip_lp_piped #(W, id_width, in_reg, stages, out_reg, rst_mode) u_pipe (
    .clk(clk), .rst_n(rst_n), .d({z, q, r}), .q({div_by_0, quotient, remainder}),
    .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
endmodule
