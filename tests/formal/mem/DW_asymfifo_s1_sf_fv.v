// Formal harness: DW_asymfifo_s1_sf with its port-level properties.
module DW_asymfifo_s1_sf_fv #(parameter data_in_width = 8, parameter data_out_width = 16,
                              parameter depth = 8, parameter ae_level = 4,
                              parameter af_level = 4, parameter err_mode = 1,
                              parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in);
  wire empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd;
  wire [data_out_width-1:0] data_out;
  DW_asymfifo_s1_sf #(data_in_width, data_out_width, depth, ae_level, af_level,
                      err_mode, rst_mode, byte_order) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
    .pop_req_n(pop_req_n), .diag_n(diag_n), .data_in(data_in),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
    .part_wd(part_wd), .data_out(data_out));
  DW_asymfifo_s1_sf_props #(data_in_width, data_out_width, depth, ae_level, af_level,
                      err_mode, rst_mode, byte_order) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
    .pop_req_n(pop_req_n), .diag_n(diag_n), .data_in(data_in),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
    .part_wd(part_wd), .data_out(data_out));
endmodule
