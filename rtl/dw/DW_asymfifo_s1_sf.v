// DW_asymfifo_s1_sf -- synchronous (single-clock) FIFO with static flags,
// different input and output widths and a flip-flop memory:
// DW_asymfifoctl_s1_sf driving a DW_ram_r_w_s_dff of
// max(data_in_width, data_out_width)-bit words.
//   Behaviour as DW_asymfifoctl_s1_sf (pack / unpack, flush_n, part_wd,
//   ram_full, byte_order). data_out is valid when !empty.
//   rst_mode 0: asynchronous reset, 1: synchronous; the memory is reset too.
//   diag_n is accepted and ignored (tie high).
module DW_asymfifo_s1_sf #(parameter data_in_width = 8, parameter data_out_width = 16,
                           parameter depth = 8, parameter ae_level = 4,
                           parameter af_level = 4, parameter err_mode = 1,
                           parameter rst_mode = 1, parameter byte_order = 0) (
  input                       clk,
  input                       rst_n,
  input                       push_req_n,
  input                       flush_n,
  input                       pop_req_n,
  input                       diag_n,
  input  [data_in_width-1:0]  data_in,
  output                      empty,
  output                      almost_empty,
  output                      half_full,
  output                      almost_full,
  output                      full,
  output                      ram_full,
  output                      error,
  output                      part_wd,
  output [data_out_width-1:0] data_out
);
  localparam integer W  = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire          we_n;
  wire [W-1:0]  wr_data, rd_data;
  wire [AW-1:0] wr_addr, rd_addr;

  DW_asymfifoctl_s1_sf #(.data_in_width(data_in_width), .data_out_width(data_out_width),
                         .depth(depth), .ae_level(ae_level), .af_level(af_level),
                         .err_mode(err_mode), .rst_mode(rst_mode), .byte_order(byte_order)) u_ctl (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .flush_n(flush_n),
    .pop_req_n(pop_req_n), .diag_n(diag_n), .data_in(data_in), .rd_data(rd_data),
    .we_n(we_n), .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .ram_full(ram_full), .error(error),
    .part_wd(part_wd), .wr_data(wr_data), .wr_addr(wr_addr), .rd_addr(rd_addr),
    .data_out(data_out));

  DW_ram_r_w_s_dff #(.data_width(W), .depth(depth), .rst_mode(rst_mode)) u_ram (
    .clk(clk), .rst_n(rst_n), .cs_n(1'b0), .wr_n(we_n),
    .rd_addr(rd_addr), .wr_addr(wr_addr), .data_in(wr_data), .data_out(rd_data));
endmodule
