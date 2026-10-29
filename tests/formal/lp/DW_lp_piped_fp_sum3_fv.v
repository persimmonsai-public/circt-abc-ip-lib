// Formal harness: DW_lp_piped_fp_sum3 with its port-level properties.
module DW_lp_piped_fp_sum3_fv #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter arch_type = 0, parameter op_iso_mode = 0, parameter id_width = 8,
  parameter in_reg = 0, parameter stages = 4, parameter out_reg = 0, parameter no_pm = 1,
  parameter rst_mode = 0) (
  input clk, rst_n, input [sig_width+exp_width:0] a, b, c, input [2:0] rnd,
  input launch, input [id_width-1:0] launch_id, input accept_n);
  wire [sig_width+exp_width:0] z;
  wire [7:0] status;
  wire pipe_full, pipe_ovf, arrive, push_out_n;
  wire [id_width-1:0] arrive_id;
  wire [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0] pipe_census;
  DW_lp_piped_fp_sum3 #(sig_width, exp_width, ieee_compliance, arch_type, op_iso_mode, id_width,
                        in_reg, stages, out_reg, no_pm, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .a(a), .b(b), .c(c), .rnd(rnd), .z(z), .status(status),
    .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
  DW_lp_piped_fp_sum3_props #(sig_width, exp_width, ieee_compliance, arch_type, op_iso_mode, id_width,
                              in_reg, stages, out_reg, no_pm, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .a(a), .b(b), .c(c), .rnd(rnd), .z(z), .status(status),
    .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf),
    .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
endmodule
