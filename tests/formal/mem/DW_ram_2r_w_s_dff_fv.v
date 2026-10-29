// Formal harness: DW_ram_2r_w_s_dff with its port-level properties.
module DW_ram_2r_w_s_dff_fv #(parameter data_width = 8, parameter depth = 8,
                              parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in);
  wire [data_width-1:0] data_rd1_out, data_rd2_out;
  DW_ram_2r_w_s_dff #(data_width, depth, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .rd1_addr(rd1_addr),
    .rd2_addr(rd2_addr), .wr_addr(wr_addr), .data_in(data_in),
    .data_rd1_out(data_rd1_out), .data_rd2_out(data_rd2_out));
  DW_ram_2r_w_s_dff_props #(data_width, depth, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .cs_n(cs_n), .wr_n(wr_n), .rd1_addr(rd1_addr),
    .rd2_addr(rd2_addr), .wr_addr(wr_addr), .data_in(data_in),
    .data_rd1_out(data_rd1_out), .data_rd2_out(data_rd2_out));
endmodule
