// Formal harness: DW_fifo_s1_df with its port-level properties.
module DW_fifo_s1_df_fv #(parameter width = 8, parameter depth = 4,
                          parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input [width-1:0] data_in);
  wire empty, almost_empty, half_full, almost_full, full, error;
  wire [width-1:0] data_out;
  DW_fifo_s1_df #(width, depth, err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .data_in(data_in),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .error(error), .data_out(data_out));
  DW_fifo_s1_df_props #(width, depth, err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .data_in(data_in),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .error(error), .data_out(data_out));
endmodule
