// Formal harness: DW_bc_3 with its port-level properties (multiclock).
module DW_bc_3_fv (
  input capture_clk, capture_en, shift_dr, mode, si, data_in);
  wire data_out, so;
  DW_bc_3 dut (.capture_clk(capture_clk), .capture_en(capture_en),
    .shift_dr(shift_dr), .mode(mode), .si(si), .data_in(data_in),
    .data_out(data_out), .so(so));
  DW_bc_3_props props (.capture_clk(capture_clk), .capture_en(capture_en),
    .shift_dr(shift_dr), .mode(mode), .si(si), .data_in(data_in),
    .data_out(data_out), .so(so));
endmodule
