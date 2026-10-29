// Formal harness: DW_fifoctl_s1_sf with its port-level properties.
module DW_fifoctl_s1_sf_fv #(parameter depth = 4, parameter ae_level = 1,
                             parameter af_level = 1, parameter err_mode = 0,
                             parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire we_n, empty, almost_empty, half_full, almost_full, full, error;
  wire [AW-1:0] wr_addr, rd_addr;
  DW_fifoctl_s1_sf #(depth, ae_level, af_level, err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .we_n(we_n), .empty(empty), .almost_empty(almost_empty),
    .half_full(half_full), .almost_full(almost_full), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
  DW_fifoctl_s1_sf_props #(depth, ae_level, af_level, err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .we_n(we_n), .empty(empty), .almost_empty(almost_empty),
    .half_full(half_full), .almost_full(almost_full), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
endmodule
