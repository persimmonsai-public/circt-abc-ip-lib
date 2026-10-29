// Formal harness: DW_stack with its port-level properties.
module DW_stack_fv #(parameter width = 8, parameter depth = 8,
                     parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, input [width-1:0] data_in);
  wire empty, full, error;
  wire [width-1:0] data_out;
  DW_stack #(width, depth, err_mode, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .data_in(data_in), .empty(empty), .full(full), .error(error), .data_out(data_out));
  DW_stack_props #(width, depth, err_mode, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .data_in(data_in), .empty(empty), .full(full), .error(error), .data_out(data_out));
endmodule
