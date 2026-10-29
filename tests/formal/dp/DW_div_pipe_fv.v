// Formal harness: DW_div_pipe with its port-level properties.
module DW_div_pipe_fv #(parameter a_width = 8, parameter b_width = 8,
                        parameter tc_mode = 0, parameter rem_mode = 1,
                        parameter num_stages = 2, parameter stall_mode = 1,
                        parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, input [a_width-1:0] a, input [b_width-1:0] b);
  wire [a_width-1:0] quotient; wire [b_width-1:0] remainder; wire divide_by_0;
  DW_div_pipe #(a_width, b_width, tc_mode, rem_mode, num_stages, stall_mode, rst_mode, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .en(en), .a(a), .b(b),
    .quotient(quotient), .remainder(remainder), .divide_by_0(divide_by_0));
  DW_div_pipe_props #(a_width, b_width, tc_mode, rem_mode, num_stages, stall_mode, rst_mode, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .en(en), .a(a), .b(b),
    .quotient(quotient), .remainder(remainder), .divide_by_0(divide_by_0));
endmodule
