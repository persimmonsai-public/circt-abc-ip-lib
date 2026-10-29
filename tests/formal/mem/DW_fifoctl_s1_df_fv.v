// Formal harness: DW_fifoctl_s1_df with its port-level properties.
module DW_fifoctl_s1_df_fv #(parameter depth = 4, parameter err_mode = 0,
                             parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire we_n, empty, almost_empty, half_full, almost_full, full, error;
  wire [AW-1:0] wr_addr, rd_addr;
  DW_fifoctl_s1_df #(depth, err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .we_n(we_n),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
  DW_fifoctl_s1_df_props #(depth, err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .we_n(we_n),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
endmodule
