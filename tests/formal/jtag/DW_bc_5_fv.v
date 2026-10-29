// Formal harness: DW_bc_5 with its port-level properties (multiclock).
module DW_bc_5_fv (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode, intest, si,
        data_in);
  wire data_out, so;
  DW_bc_5 dut (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode(mode), .intest(intest), .si(si), .data_in(data_in), .data_out(data_out),
    .so(so));
  DW_bc_5_props props (.capture_clk(capture_clk), .update_clk(update_clk),
    .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr),
    .mode(mode), .intest(intest), .si(si), .data_in(data_in), .data_out(data_out),
    .so(so));
endmodule
