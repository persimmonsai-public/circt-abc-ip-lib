// Formal harness: DW_bc_7 with its port-level properties (multiclock).
module DW_bc_7_fv (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode1, mode2, si,
        pin_input, control_out, output_data);
  wire ic_input, data_out, so;
  DW_bc_7 dut (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode1(mode1), .mode2(mode2), .si(si), .pin_input(pin_input),
    .control_out(control_out), .output_data(output_data), .ic_input(ic_input),
    .data_out(data_out), .so(so));
  DW_bc_7_props props (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode1(mode1), .mode2(mode2), .si(si), .pin_input(pin_input),
    .control_out(control_out), .output_data(output_data), .ic_input(ic_input),
    .data_out(data_out), .so(so));
endmodule
