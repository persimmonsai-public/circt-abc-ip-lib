// Formal harness: DW_ram_2r_w_a_dff with its port-level properties (multiclock).
module DW_ram_2r_w_a_dff_fv #(parameter data_width = 8, parameter depth = 8,
                              parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in);
  wire [data_width-1:0] data_rd1_out, data_rd2_out;
  DW_ram_2r_w_a_dff #(data_width, depth, rst_mode) dut (
    .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .test_mode(test_mode), .test_clk(test_clk),
    .rd1_addr(rd1_addr), .rd2_addr(rd2_addr), .wr_addr(wr_addr), .data_in(data_in),
    .data_rd1_out(data_rd1_out), .data_rd2_out(data_rd2_out));
  DW_ram_2r_w_a_dff_props #(data_width, depth, rst_mode) props (
    .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .test_mode(test_mode), .test_clk(test_clk),
    .rd1_addr(rd1_addr), .rd2_addr(rd2_addr), .wr_addr(wr_addr), .data_in(data_in),
    .data_rd1_out(data_rd1_out), .data_rd2_out(data_rd2_out));
endmodule
