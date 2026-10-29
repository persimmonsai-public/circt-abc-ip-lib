// DW_asymdata_outbuf -- output buffer of an asymmetric FIFO: hands out the
// FIFO's oldest word (data_in, in_width bits) as K = in_width / out_width
// subwords (in_width must be a multiple of out_width).
//   data_out = the current subword of data_in. Each pop (pop_req_n = 0
//   while fifo_empty = 0) advances one subword; the K-th pop also pops the
//   FIFO word (pop_wd_n = 0, combinational).
//   byte_order 0: the first subword is the most significant one; 1: the
//   least significant.
//   part_wd = at least one subword of the current word already popped.
//   pop_error: set at an edge where pop_req_n = 0 while fifo_empty = 1
//   (the pop is ignored), then held until rst_pop_n / init_pop_n.
//   rst_pop_n: asynchronous; init_pop_n: synchronous; both active low.
//   err_mode is accepted and ignored.
module DW_asymdata_outbuf #(parameter in_width = 16, parameter out_width = 8,
                            parameter err_mode = 0, parameter byte_order = 0) (
  input                  clk_pop,
  input                  rst_pop_n,
  input                  init_pop_n,
  input                  pop_req_n,
  input  [in_width-1:0]  data_in,
  input                  fifo_empty,
  output                 pop_wd_n,
  output [out_width-1:0] data_out,
  output                 part_wd,
  output                 pop_error
);
  localparam integer N  = out_width;
  localparam integer K  = in_width / out_width;
  localparam integer KW = (K > 1) ? $clog2(K) : 1;

  reg [KW-1:0] sub;                  // subwords of the current word popped
  reg          err_q;

  wire pop  = ~pop_req_n & ~fifo_empty;
  wire last = (sub == K - 1);

  // the subword at position `sub`: OR of the masked candidates
  wire [K*N-1:0] acc;
  genvar j;
  generate
    for (j = 0; j < K; j = j + 1) begin : g_p
      localparam integer P = (byte_order == 0) ? (K - 1 - j) : j;
      wire [N-1:0] cand = (sub == j) ? data_in[P*N +: N] : {N{1'b0}};
      if (j == 0) begin : g_first
        assign acc[N-1:0] = cand;
      end else begin : g_more
        assign acc[j*N +: N] = acc[(j-1)*N +: N] | cand;
      end
    end
  endgenerate

  always @(posedge clk_pop or negedge rst_pop_n)
    if (!rst_pop_n) begin
      sub <= {KW{1'b0}}; err_q <= 1'b0;
    end else if (!init_pop_n) begin
      sub <= {KW{1'b0}}; err_q <= 1'b0;
    end else begin
      sub <= (!pop || K == 1) ? sub : (last ? {KW{1'b0}} : sub + 1'b1);
      err_q <= err_q | (~pop_req_n & fifo_empty);
    end

  assign pop_wd_n  = ~(pop & last);
  assign data_out  = acc[(K-1)*N +: N];
  assign part_wd   = (sub != 0);
  assign pop_error = err_q;
endmodule
