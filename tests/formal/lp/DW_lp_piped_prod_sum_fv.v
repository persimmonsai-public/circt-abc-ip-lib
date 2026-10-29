// Formal harness: DW_lp_piped_prod_sum with its port-level properties.
module DW_lp_piped_prod_sum_fv #(parameter a_width = 8, parameter b_width = 8, parameter num_inputs = 2,
                                 parameter sum_width = 17, parameter id_width = 8, parameter in_reg = 0,
                                 parameter stages = 2, parameter out_reg = 0, parameter tc_mode = 0,
                                 parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, input [a_width*num_inputs-1:0] a, input [b_width*num_inputs-1:0] b, input launch, input [id_width-1:0] launch_id, input accept_n);
  wire [sum_width-1:0] sum;
  wire pipe_full, pipe_ovf, arrive, push_out_n;
  wire [id_width-1:0] arrive_id;
  wire [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0] pipe_census;
  DW_lp_piped_prod_sum #(a_width, b_width, num_inputs, sum_width, id_width, in_reg, stages, out_reg, tc_mode, rst_mode, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .a(a), .b(b), .sum(sum), .launch(launch),
    .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .accept_n(accept_n),
    .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
  DW_lp_piped_prod_sum_props #(a_width, b_width, num_inputs, sum_width, id_width, in_reg, stages, out_reg, tc_mode, rst_mode, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .a(a), .b(b), .sum(sum), .launch(launch),
    .launch_id(launch_id), .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .accept_n(accept_n),
    .arrive(arrive), .arrive_id(arrive_id), .push_out_n(push_out_n),
    .pipe_census(pipe_census));
endmodule
