// DW_fifo_s2_sf -- dual-clock FIFO with static flags and a flip-flop memory:
// DW_fifoctl_s2_sf driving a DW_ram_r_w_s_dff written on clk_push.
//   Push/pop rules, flags, errors and pointer synchronization as
//   DW_fifoctl_s2_sf. data_out = the oldest word (valid when !pop_empty).
//   rst_mode: 0 async reset incl. memory; 1 sync incl. memory;
//             2 async, memory not reset; 3 sync, memory not reset.
//   Synchronous resets act in each domain on its own clock (the memory on
//   clk_push).
module DW_fifo_s2_sf #(parameter width = 8, parameter depth = 8,
                       parameter push_ae_lvl = 2, parameter push_af_lvl = 2,
                       parameter pop_ae_lvl = 2, parameter pop_af_lvl = 2,
                       parameter err_mode = 0, parameter push_sync = 2,
                       parameter pop_sync = 2, parameter rst_mode = 0) (
  input              clk_push,
  input              clk_pop,
  input              rst_n,
  input              push_req_n,
  input              pop_req_n,
  input  [width-1:0] data_in,
  output             push_empty,
  output             push_ae,
  output             push_hf,
  output             push_af,
  output             push_full,
  output             push_error,
  output             pop_empty,
  output             pop_ae,
  output             pop_hf,
  output             pop_af,
  output             pop_full,
  output             pop_error,
  output [width-1:0] data_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);
  wire          we_n;
  wire [AW-1:0] wr_addr, rd_addr;
  wire [CW-1:0] push_word_count, pop_word_count;
  wire          ram_rst_n = (rst_mode < 2) ? rst_n : 1'b1;

  DW_fifoctl_s2_sf #(.depth(depth), .push_ae_lvl(push_ae_lvl), .push_af_lvl(push_af_lvl),
                     .pop_ae_lvl(pop_ae_lvl), .pop_af_lvl(pop_af_lvl), .err_mode(err_mode),
                     .push_sync(push_sync), .pop_sync(pop_sync), .rst_mode(rst_mode % 2),
                     .tst_mode(0)) u_ctl (
    .clk_push(clk_push), .clk_pop(clk_pop), .rst_n(rst_n),
    .push_req_n(push_req_n), .pop_req_n(pop_req_n), .we_n(we_n),
    .push_empty(push_empty), .push_ae(push_ae), .push_hf(push_hf), .push_af(push_af),
    .push_full(push_full), .push_error(push_error),
    .pop_empty(pop_empty), .pop_ae(pop_ae), .pop_hf(pop_hf), .pop_af(pop_af),
    .pop_full(pop_full), .pop_error(pop_error),
    .wr_addr(wr_addr), .rd_addr(rd_addr),
    .push_word_count(push_word_count), .pop_word_count(pop_word_count), .test(1'b0));

  DW_ram_r_w_s_dff #(.data_width(width), .depth(depth), .rst_mode(rst_mode % 2)) u_ram (
    .clk(clk_push), .rst_n(ram_rst_n), .cs_n(1'b0), .wr_n(we_n),
    .rd_addr(rd_addr), .wr_addr(wr_addr), .data_in(data_in), .data_out(data_out));
endmodule
