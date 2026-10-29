// Formal harness: DW_piped_mac with its port-level properties.
module DW_piped_mac_fv #(parameter a_width = 8, parameter b_width = 8,
                         parameter acc_width = 16, parameter tc = 0,
                         parameter pipe_reg = 0, parameter id_width = 1,
                         parameter no_pm = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, init_n, clr_acc_n, input [a_width-1:0] a, input [b_width-1:0] b,
  input launch, input [id_width-1:0] launch_id, input accept_n);
  wire [acc_width-1:0] acc;
  wire pipe_full, pipe_ovf, arrive, push_out_n;
  wire [id_width-1:0] arrive_id;
  wire [2:0] pipe_census;
  DW_piped_mac #(a_width, b_width, acc_width, tc, pipe_reg, id_width, no_pm, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .clr_acc_n(clr_acc_n), .a(a), .b(b),
    .acc(acc), .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full),
    .pipe_ovf(pipe_ovf), .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(pipe_census));
  DW_piped_mac_props #(a_width, b_width, acc_width, tc, pipe_reg, id_width, no_pm, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .clr_acc_n(clr_acc_n), .a(a), .b(b),
    .acc(acc), .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full),
    .pipe_ovf(pipe_ovf), .accept_n(accept_n), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(pipe_census));
endmodule
