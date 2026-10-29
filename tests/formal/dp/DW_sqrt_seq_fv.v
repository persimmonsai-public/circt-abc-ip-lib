// Formal harness: DW_sqrt_seq with its port-level properties.
module DW_sqrt_seq_fv #(parameter width = 6, parameter tc_mode = 0,
                        parameter num_cyc = 3, parameter rst_mode = 0,
                        parameter input_mode = 1, parameter output_mode = 1,
                        parameter early_start = 0) (
  input clk, rst_n, hold, start, input [width-1:0] a);
  wire complete; wire [(width+1)/2-1:0] root;
  DW_sqrt_seq #(width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start) dut (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .complete(complete), .root(root));
  DW_sqrt_seq_props #(width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start) props (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .complete(complete), .root(root));
endmodule
