// Formal harness: DW_ram_rw_a_dff with its port-level properties (multiclock).
module DW_ram_rw_a_dff_fv #(parameter data_width = 8, parameter depth = 8,
                            parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rw_addr,
  input [data_width-1:0] data_in);
  wire [data_width-1:0] data_out;
  DW_ram_rw_a_dff #(data_width, depth, rst_mode) dut (
    .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .test_mode(test_mode), .test_clk(test_clk),
    .rw_addr(rw_addr), .data_in(data_in), .data_out(data_out));
  DW_ram_rw_a_dff_props #(data_width, depth, rst_mode) props (
    .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .test_mode(test_mode), .test_clk(test_clk),
    .rw_addr(rw_addr), .data_in(data_in), .data_out(data_out));
endmodule
