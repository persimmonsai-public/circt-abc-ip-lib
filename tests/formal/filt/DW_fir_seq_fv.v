// Formal harness: DW_fir_seq with its port-level properties.
module DW_fir_seq_fv #(parameter data_in_width = 8, parameter coef_width = 8,
                       parameter data_out_width = 16, parameter order = 6) (
  input clk, rst_n, coef_shift_en, tc, run, input [data_in_width-1:0] data_in,
  input [coef_width-1:0] coef_in, input [data_out_width-1:0] init_acc_val);
  wire start, hold; wire [data_out_width-1:0] data_out;
  DW_fir_seq #(data_in_width, coef_width, data_out_width, order) dut (
    .clk(clk), .rst_n(rst_n), .coef_shift_en(coef_shift_en), .tc(tc), .run(run),
    .data_in(data_in), .coef_in(coef_in), .init_acc_val(init_acc_val),
    .start(start), .hold(hold), .data_out(data_out));
  DW_fir_seq_props #(data_in_width, coef_width, data_out_width, order) props (
    .clk(clk), .rst_n(rst_n), .coef_shift_en(coef_shift_en), .tc(tc), .run(run),
    .data_in(data_in), .coef_in(coef_in), .init_acc_val(init_acc_val),
    .start(start), .hold(hold), .data_out(data_out));
`ifdef CIP_AUX
  // helper invariants (DW_fir_seq_aux.v); internal signals wired by flow/formal.py
  DW_fir_seq_aux #(data_in_width, coef_width, data_out_width, order) aux (.clk(clk), .rst_n(rst_n));
`endif
endmodule
