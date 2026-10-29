// DW_lp_fifo_1c_df -- single-clock FIFO with dynamic, event-driven flags.
//   push_n / pop_n: active low. A push is accepted when the FIFO is not
//     full, or when it is full and a pop happens in the same cycle; a pop
//     when empty is ignored.
//   data_out: the oldest word (first-word fall-through, no read latency);
//     undefined while empty.
//   word_cnt = n, the number of words. empty = (n == 0), full =
//     (n == depth), half_full = (n >= (depth+1)/2).
//   almost_empty / almost_full are registers, recomputed only at an edge
//   where the word count changes or level_change = 1 (otherwise they hold),
//   from the next word count and the ae_level / af_level ports at that edge:
//     almost_empty = n <= ae_level
//     almost_full  = n >= depth - af_level (af_from_top = 1)
//                    n >= af_level         (af_from_top = 0)
//   error: push while full (without a pop) or pop while empty;
//     err_mode 0, 1: latched until reset / init; 2: that cycle only.
//   rst_mode: 0 asynchronous, 1 synchronous rst_n; init_n: synchronous.
//     Both active low; both empty the FIFO (almost_empty = 1,
//     almost_full = 0, error = 0). The storage is not reset.
//   mem_mode, arch_type and ram_re_ext are accepted and ignored: the
//   storage is flip-flops read without latency.
module DW_lp_fifo_1c_df #(parameter width = 8, parameter depth = 8,
                          parameter mem_mode = 3, parameter arch_type = 1,
                          parameter af_from_top = 1, parameter ram_re_ext = 0,
                          parameter err_mode = 0, parameter rst_mode = 0) (
  input                          clk,
  input                          rst_n,
  input                          init_n,
  input  [$clog2(depth+1)-1:0]   ae_level,
  input  [$clog2(depth+1)-1:0]   af_level,
  input                          level_change,
  input                          push_n,
  input  [width-1:0]             data_in,
  input                          pop_n,
  output [width-1:0]             data_out,
  output [$clog2(depth+1)-1:0]   word_cnt,
  output                         empty,
  output                         almost_empty,
  output                         half_full,
  output                         almost_full,
  output                         full,
  output                         error
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);
  localparam [CW-1:0] D = depth;

  reg [width-1:0] mem [0:depth-1];
  reg [AW-1:0]    wp, rp;
  reg [CW-1:0]    cnt;
  reg             ae_q, af_q, err_q;

  wire is_full  = (cnt == D);
  wire is_empty = (cnt == 0);
  wire push = ~push_n & (~is_full | ~pop_n);
  wire pop  = ~pop_n & ~is_empty;
  wire err_now = (~push_n & is_full & pop_n) | (~pop_n & is_empty);

  wire [AW-1:0] wp_d  = ~push ? wp : (wp == depth - 1) ? {AW{1'b0}} : wp + 1'b1;
  wire [AW-1:0] rp_d  = ~pop  ? rp : (rp == depth - 1) ? {AW{1'b0}} : rp + 1'b1;
  wire [CW-1:0] cnt_d = cnt + {{(CW-1){1'b0}}, push} - {{(CW-1){1'b0}}, pop};
  wire          err_d = (err_mode == 2) ? err_now : (err_q | err_now);
  wire          upd   = (push != pop) | level_change;
  // from the top: n >= depth - af_level, i.e. n + af_level >= depth (no wrap)
  wire          af_now = (af_from_top != 0) ? ({1'b0, cnt_d} + {1'b0, af_level} >= {1'b0, D})
                                            : (cnt_d >= af_level);
  wire          ae_d  = upd ? (cnt_d <= ae_level) : ae_q;
  wire          af_d  = upd ? af_now : af_q;

  always @(posedge clk)
    if (push) mem[wp] <= data_in;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          wp <= {AW{1'b0}}; rp <= {AW{1'b0}}; cnt <= {CW{1'b0}};
          ae_q <= 1'b1; af_q <= 1'b0; err_q <= 1'b0;
        end else if (!init_n) begin
          wp <= {AW{1'b0}}; rp <= {AW{1'b0}}; cnt <= {CW{1'b0}};
          ae_q <= 1'b1; af_q <= 1'b0; err_q <= 1'b0;
        end else begin
          wp <= wp_d; rp <= rp_d; cnt <= cnt_d;
          ae_q <= ae_d; af_q <= af_d; err_q <= err_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n || !init_n) begin
          wp <= {AW{1'b0}}; rp <= {AW{1'b0}}; cnt <= {CW{1'b0}};
          ae_q <= 1'b1; af_q <= 1'b0; err_q <= 1'b0;
        end else begin
          wp <= wp_d; rp <= rp_d; cnt <= cnt_d;
          ae_q <= ae_d; af_q <= af_d; err_q <= err_d;
        end
    end
  endgenerate

  assign data_out     = mem[rp];
  assign word_cnt     = cnt;
  assign empty        = is_empty;
  assign full         = is_full;
  assign half_full    = (cnt >= (depth + 1) / 2);
  assign almost_empty = ae_q;
  assign almost_full  = af_q;
  assign error        = err_q;
endmodule
