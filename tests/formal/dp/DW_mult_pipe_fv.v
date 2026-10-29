// Formal harness: DW_mult_pipe with its port-level properties.
module DW_mult_pipe_fv #(parameter a_width = 2, parameter b_width = 2,
                         parameter num_stages = 2, parameter stall_mode = 1,
                         parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc, input [a_width-1:0] a, input [b_width-1:0] b);
  wire [a_width+b_width-1:0] product;
  DW_mult_pipe #(a_width, b_width, num_stages, stall_mode, rst_mode, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .product(product));
  DW_mult_pipe_props #(a_width, b_width, num_stages, stall_mode, rst_mode, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .en(en), .tc(tc), .a(a), .b(b), .product(product));
endmodule
