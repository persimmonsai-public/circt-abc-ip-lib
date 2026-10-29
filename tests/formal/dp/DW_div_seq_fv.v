// Formal harness: DW_div_seq with its port-level properties.
module DW_div_seq_fv #(parameter a_width = 3, parameter b_width = 3,
                       parameter tc_mode = 0, parameter num_cyc = 3,
                       parameter rst_mode = 0, parameter input_mode = 1,
                       parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b);
  wire complete, divide_by_0; wire [a_width-1:0] quotient; wire [b_width-1:0] remainder;
  DW_div_seq #(a_width, b_width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start) dut (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b), .complete(complete),
    .divide_by_0(divide_by_0), .quotient(quotient), .remainder(remainder));
  DW_div_seq_props #(a_width, b_width, tc_mode, num_cyc, rst_mode, input_mode, output_mode, early_start) props (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b), .complete(complete),
    .divide_by_0(divide_by_0), .quotient(quotient), .remainder(remainder));
endmodule
