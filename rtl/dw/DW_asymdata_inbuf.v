// DW_asymdata_inbuf -- input buffer of an asymmetric FIFO: packs K =
// out_width / in_width pushed subwords into one word for the FIFO
// (out_width must be a multiple of in_width).
//   K - 1 partial-word registers stage subwords. The K-th push assembles
//   the word on data_out with push_wd_n = 0 (combinational).
//   flush_n = 0 with subwords staged pushes the partial word; its unfilled
//   subwords are 0 (flush_value = 0) or all ones (1). A push in the same
//   cycle becomes the first subword of the next word.
//   byte_order 0: the first subword sits in the most significant bits;
//   1: in the least significant bits.
//   part_wd = at least one subword staged; inbuf_full = K - 1 staged.
//   push_error: set at an edge where a word was pushed (push_wd_n = 0)
//   while fifo_full = 1, then held until rst_push_n / init_push_n. The
//   buffer does not wait for the FIFO: the word is offered regardless.
//   data_out is undefined while push_wd_n = 1.
//   rst_push_n: asynchronous; init_push_n: synchronous; both active low,
//   both empty the buffer. err_mode is accepted and ignored.
module DW_asymdata_inbuf #(parameter in_width = 8, parameter out_width = 16,
                           parameter err_mode = 0, parameter byte_order = 0,
                           parameter flush_value = 0) (
  input                  clk_push,
  input                  rst_push_n,
  input                  init_push_n,
  input                  push_req_n,
  input  [in_width-1:0]  data_in,
  input                  flush_n,
  input                  fifo_full,
  output                 push_wd_n,
  output [out_width-1:0] data_out,
  output                 inbuf_full,
  output                 part_wd,
  output                 push_error
);
  localparam integer N  = in_width;
  localparam integer K  = out_width / in_width;
  localparam integer KW = (K > 1) ? $clog2(K) : 1;

  reg  [KW-1:0]        sub;          // subwords staged
  reg  [out_width-1:0] stage;        // staged subwords at their positions
  reg                  err_q;

  wire push  = ~push_req_n;
  wire flush = ~flush_n & (sub != 0);
  wire last  = (sub == K - 1);
  wire wd    = flush | (push & last);

  // data_in at subword `sub`, at subword 0, and the fill of the subwords
  // after the staged ones (for a flush)
  wire [out_width-1:0] put_in, put_first, fill;
  genvar j;
  generate
    for (j = 0; j < K; j = j + 1) begin : g_sub
      localparam integer P = (byte_order == 0) ? (K - 1 - j) : j;
      assign put_in[P*N +: N]    = (sub == j) ? data_in : {N{1'b0}};
      assign put_first[P*N +: N] = (j == 0)   ? data_in : {N{1'b0}};
      assign fill[P*N +: N]      = (j >= sub) ? {N{flush_value != 0}} : {N{1'b0}};
    end
  endgenerate

  wire [KW-1:0]        sub_d   = flush ? (push ? 1 : 0)
                               : push  ? (last ? 0 : sub + 1'b1) : sub;
  wire [out_width-1:0] stage_d = flush ? (push ? put_first : {out_width{1'b0}})
                               : push  ? (last ? {out_width{1'b0}} : stage | put_in) : stage;

  always @(posedge clk_push or negedge rst_push_n)
    if (!rst_push_n) begin
      sub <= {KW{1'b0}}; stage <= {out_width{1'b0}}; err_q <= 1'b0;
    end else if (!init_push_n) begin
      sub <= {KW{1'b0}}; stage <= {out_width{1'b0}}; err_q <= 1'b0;
    end else begin
      sub <= (K > 1) ? sub_d : {KW{1'b0}};
      stage <= stage_d;
      err_q <= err_q | (wd & fifo_full);
    end

  assign push_wd_n  = ~wd;
  assign data_out   = flush ? (stage | fill) : (stage | put_in);
  assign inbuf_full = last & (K > 1);
  assign part_wd    = (sub != 0);
  assign push_error = err_q;
endmodule
