// Formal harness: DW_stackctl with its port-level properties.
module DW_stackctl_fv #(parameter depth = 8, parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire we_n, empty, full, error;
  wire [AW-1:0] wr_addr, rd_addr;
  DW_stackctl #(depth, err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .we_n(we_n), .empty(empty), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
  DW_stackctl_props #(depth, err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .we_n(we_n), .empty(empty), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));
endmodule
