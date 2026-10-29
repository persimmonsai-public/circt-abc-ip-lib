// DW_fifoctl_s1_df -- synchronous (single-clock) FIFO controller with dynamic
// flags (levels from input ports), for an external RAM with a synchronous
// write port and an asynchronous read port (e.g. DW_ram_r_w_s_dff).
//   push_req_n / pop_req_n : active low. A push is accepted when the FIFO is
//     not full, or when it is full and a pop happens in the same cycle; a pop
//     when empty is ignored.
//   we_n    = low in a cycle whose push is accepted (RAM write enable).
//   wr_addr = where the next word is written, rd_addr = the oldest word.
//   Flags, from the word count n:
//     empty        n == 0              almost_empty n <= ae_level
//     half_full    n >= (depth+1)/2    almost_full  n >= af_thresh
//     full         n == depth
//   error: push while full (without a pop) or pop while empty.
//     err_mode 0, 1: latched until reset;  2: that cycle only.
//   rst_mode: 0 asynchronous reset, 1 synchronous.  diag_n is ignored.
module DW_fifoctl_s1_df #(parameter depth = 4, parameter err_mode = 0,
                          parameter rst_mode = 0) (
  input                                      clk,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      pop_req_n,
  input                                      diag_n,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] af_thresh,
  output                                     we_n,
  output                                     empty,
  output                                     almost_empty,
  output                                     half_full,
  output                                     almost_full,
  output                                     full,
  output                                     error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);

  reg [AW-1:0] wp, rp;
  reg [CW-1:0] cnt;
  reg          err_q;

  wire is_full  = (cnt == depth);
  wire is_empty = (cnt == 0);
  wire push = ~push_req_n & (~is_full | ~pop_req_n);
  wire pop  = ~pop_req_n & ~is_empty;
  wire err_now = (~push_req_n & is_full & pop_req_n) | (~pop_req_n & is_empty);

  wire [AW-1:0] wp_d = ~push ? wp : (wp == depth - 1) ? {AW{1'b0}} : wp + 1'b1;
  wire [AW-1:0] rp_d = ~pop  ? rp : (rp == depth - 1) ? {AW{1'b0}} : rp + 1'b1;
  wire [CW-1:0] cnt_d = cnt + {{(CW-1){1'b0}}, push} - {{(CW-1){1'b0}}, pop};
  wire          err_d = (err_mode == 2) ? err_now : (err_q | err_now);

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          wp <= {AW{1'b0}}; rp <= {AW{1'b0}}; cnt <= {CW{1'b0}}; err_q <= 1'b0;
        end else begin
          wp <= wp_d; rp <= rp_d; cnt <= cnt_d; err_q <= err_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          wp <= {AW{1'b0}}; rp <= {AW{1'b0}}; cnt <= {CW{1'b0}}; err_q <= 1'b0;
        end else begin
          wp <= wp_d; rp <= rp_d; cnt <= cnt_d; err_q <= err_d;
        end
    end
  endgenerate

  assign we_n         = ~push;
  assign wr_addr      = wp;
  assign rd_addr      = rp;
  assign empty        = is_empty;
  assign almost_empty = (cnt <= ae_level);
  assign half_full    = (cnt >= (depth + 1) / 2);
  assign almost_full  = (cnt >= af_thresh);
  assign full         = is_full;
  assign error        = err_q;
endmodule
