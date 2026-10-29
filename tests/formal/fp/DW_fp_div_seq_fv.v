// Formal harness: DW_fp_div_seq with its port-level properties.
module DW_fp_div_seq_fv #(parameter sig_width = 23, parameter exp_width = 8,
                          parameter ieee_compliance = 0, parameter num_cyc = 4,
                          parameter rst_mode = 0, parameter input_mode = 1,
                          parameter output_mode = 1, parameter early_start = 0,
                          parameter internal_reg = 1) (
  input clk, rst_n, start, input [sig_width+exp_width:0] a, b, input [2:0] rnd);
  wire [sig_width+exp_width:0] z; wire [7:0] status; wire complete;
  DW_fp_div_seq #(sig_width, exp_width, ieee_compliance, num_cyc, rst_mode, input_mode,
                  output_mode, early_start, internal_reg) dut (
    .a(a), .b(b), .rnd(rnd), .clk(clk), .rst_n(rst_n), .start(start),
    .z(z), .status(status), .complete(complete));
  DW_fp_div_seq_props #(sig_width, exp_width, ieee_compliance, num_cyc, rst_mode, input_mode,
                        output_mode, early_start, internal_reg) props (
    .a(a), .b(b), .rnd(rnd), .clk(clk), .rst_n(rst_n), .start(start),
    .z(z), .status(status), .complete(complete));
endmodule
