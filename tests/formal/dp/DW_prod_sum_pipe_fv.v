// Formal harness: DW_prod_sum_pipe with its port-level properties.
module DW_prod_sum_pipe_fv #(parameter a_width = 2, parameter b_width = 2,
                             parameter num_inputs = 2, parameter sum_width = 4,
                             parameter num_stages = 2, parameter stall_mode = 1,
                             parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc,
  input [a_width*num_inputs-1:0] a, input [b_width*num_inputs-1:0] b);
  wire [sum_width-1:0] sum;
  DW_prod_sum_pipe #(a_width, b_width, num_inputs, sum_width, num_stages, stall_mode, rst_mode, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .sum(sum));
  DW_prod_sum_pipe_props #(a_width, b_width, num_inputs, sum_width, num_stages, stall_mode, rst_mode, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .sum(sum));
endmodule
