// Formal harness: DW_bc_1 with its port-level properties (multiclock).
module DW_bc_1_fv (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode, si,
        data_in);
  wire data_out, so;
  DW_bc_1 dut (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode(mode), .si(si), .data_in(data_in), .data_out(data_out), .so(so));
  DW_bc_1_props props (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode(mode), .si(si), .data_in(data_in), .data_out(data_out), .so(so));
endmodule
