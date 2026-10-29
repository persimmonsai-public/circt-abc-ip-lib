// Formal harness: DW_sqrt_pipe with its port-level properties.
module DW_sqrt_pipe_fv #(parameter width = 2, parameter tc_mode = 0,
                         parameter num_stages = 2, parameter stall_mode = 1,
                         parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, input [width-1:0] a);
  wire [(width+1)/2-1:0] root;
  DW_sqrt_pipe #(width, tc_mode, num_stages, stall_mode, rst_mode, op_iso_mode) dut (
    .clk(clk), .rst_n(rst_n), .en(en), .a(a), .root(root));
  DW_sqrt_pipe_props #(width, tc_mode, num_stages, stall_mode, rst_mode, op_iso_mode) props (
    .clk(clk), .rst_n(rst_n), .en(en), .a(a), .root(root));
endmodule
