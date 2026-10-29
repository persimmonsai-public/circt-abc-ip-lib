// Formal harness: DW_bc_4 with its port-level properties (multiclock).
module DW_bc_4_fv (
  input capture_clk, capture_en, shift_dr, si, data_in);
  wire so, data_out;
  DW_bc_4 dut (.capture_clk(capture_clk), .capture_en(capture_en),
    .shift_dr(shift_dr), .si(si), .data_in(data_in), .so(so), .data_out(data_out));
  DW_bc_4_props props (.capture_clk(capture_clk), .capture_en(capture_en),
    .shift_dr(shift_dr), .si(si), .data_in(data_in), .so(so), .data_out(data_out));
endmodule
