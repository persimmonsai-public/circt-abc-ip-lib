// Formal harness: DW_bc_9 with its port-level properties (multiclock).
module DW_bc_9_fv (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode1, mode2, si,
        pin_input, output_data);
  wire data_out, so;
  DW_bc_9 dut (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode1(mode1), .mode2(mode2), .si(si), .pin_input(pin_input),
    .output_data(output_data), .data_out(data_out), .so(so));
  DW_bc_9_props props (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode1(mode1), .mode2(mode2), .si(si), .pin_input(pin_input),
    .output_data(output_data), .data_out(data_out), .so(so));
endmodule
