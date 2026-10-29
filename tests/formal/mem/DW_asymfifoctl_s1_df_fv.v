// Formal harness: DW_asymfifoctl_s1_df with its port-level properties. rd_data
// is a free input (any RAM content): the properties check the RAM interface
// (we_n, wr_addr, wr_data, rd_addr) and data_out as a function of rd_data.
module DW_asymfifoctl_s1_df_fv #(parameter data_in_width = 8, parameter data_out_width = 16,
                                 parameter depth = 8, parameter err_mode = 1,
                                 parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  input [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] rd_data,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh);
  localparam integer W  = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire we_n, empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd;
  wire [W-1:0] wr_data;
  wire [AW-1:0] wr_addr, rd_addr;
  wire [data_out_width-1:0] data_out;
  DW_asymfifoctl_s1_df #(data_in_width, data_out_width, depth,
                         err_mode, rst_mode, byte_order) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
    .pop_req_n(pop_req_n), .diag_n(diag_n), .data_in(data_in), .rd_data(rd_data),
    .ae_level(ae_level), .af_thresh(af_thresh),
    .we_n(we_n), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
    .part_wd(part_wd), .wr_data(wr_data), .wr_addr(wr_addr), .rd_addr(rd_addr),
    .data_out(data_out));
  DW_asymfifoctl_s1_df_props #(data_in_width, data_out_width, depth,
                               err_mode, rst_mode, byte_order) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
    .pop_req_n(pop_req_n), .diag_n(diag_n), .data_in(data_in), .rd_data(rd_data),
    .ae_level(ae_level), .af_thresh(af_thresh),
    .we_n(we_n), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
    .part_wd(part_wd), .wr_data(wr_data), .wr_addr(wr_addr), .rd_addr(rd_addr),
    .data_out(data_out));
endmodule
