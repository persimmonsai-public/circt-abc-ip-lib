// DW_fifo_s1_df -- synchronous (single-clock) FIFO with dynamic flags and a
// flip-flop memory: DW_fifoctl_s1_df driving a DW_ram_r_w_s_dff.
//   Push/pop rules, flags and error as DW_fifoctl_s1_df:
//     almost_empty = n <= ae_level, almost_full = n >= af_thresh (inputs).
//   data_out = the oldest word (valid when !empty).
//   rst_mode: 0 async reset incl. memory; 1 sync incl. memory;
//             2 async, memory not reset; 3 sync, memory not reset.
//   diag_n is accepted and ignored (tie high).
module DW_fifo_s1_df #(parameter width = 8, parameter depth = 4,
                       parameter err_mode = 0, parameter rst_mode = 0) (
  input                                      clk,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      pop_req_n,
  input                                      diag_n,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] af_thresh,
  input  [width-1:0]                         data_in,
  output                                     empty,
  output                                     almost_empty,
  output                                     half_full,
  output                                     almost_full,
  output                                     full,
  output                                     error,
  output [width-1:0]                         data_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  wire          we_n;
  wire [AW-1:0] wr_addr, rd_addr;
  wire          ram_rst_n = (rst_mode < 2) ? rst_n : 1'b1;

  DW_fifoctl_s1_df #(.depth(depth), .err_mode(err_mode), .rst_mode(rst_mode % 2)) u_ctl (
    .clk(clk), .rst_n(rst_n), .push_req_n(push_req_n), .pop_req_n(pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .we_n(we_n),
    .empty(empty), .almost_empty(almost_empty), .half_full(half_full),
    .almost_full(almost_full), .full(full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));

  DW_ram_r_w_s_dff #(.data_width(width), .depth(depth), .rst_mode(rst_mode % 2)) u_ram (
    .clk(clk), .rst_n(ram_rst_n), .cs_n(1'b0), .wr_n(we_n),
    .rd_addr(rd_addr), .wr_addr(wr_addr), .data_in(data_in), .data_out(data_out));
endmodule
