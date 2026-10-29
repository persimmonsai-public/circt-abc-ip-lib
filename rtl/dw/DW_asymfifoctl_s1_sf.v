// DW_asymfifoctl_s1_sf -- synchronous (single-clock) FIFO controller with
// static flags and different input and output widths, for an external RAM
// of max(data_in_width, data_out_width)-bit words (synchronous write,
// asynchronous read, e.g. DW_ram_r_w_s_dff). One width must be an integer
// multiple K of the other.
//   RAM-word bookkeeping, flags and error are those of DW_fifoctl_s1_sf
//   (counted in RAM words; ram_full = n == depth); see doc/families/mem.md.
//   data_in narrower (pack): pushes collect K subwords in a staging register;
//     the K-th push writes the assembled word. flush_n = 0 writes a partial
//     word (unfilled subwords 0); a push in the same cycle then starts the
//     next word. part_wd = the staging register holds subwords.
//     full = ram_full and the staging register holds K-1 subwords (the next
//     push could not be accepted).
//   data_in wider (unpack): a push writes one RAM word; data_out is the
//     current subword of the oldest word, each pop advances one subword and
//     the K-th pop releases the word. full = ram_full; part_wd = 0; flush_n
//     is ignored.
//   byte_order 0: the first subword sits in the most significant bits;
//   1: in the least significant bits.
//   A write the RAM cannot take (ram_full without a word pop in the same
//   cycle) is refused and flagged as error, like a pop while empty.
//   err_mode 0, 1: latched; 2: that cycle only. rst_mode 0 asynchronous,
//   1 synchronous. diag_n is ignored.
module DW_asymfifoctl_s1_sf #(parameter data_in_width = 8, parameter data_out_width = 16,
                              parameter depth = 8, parameter ae_level = 4,
                              parameter af_level = 4, parameter err_mode = 1,
                              parameter rst_mode = 1, parameter byte_order = 0) (
  input                                      clk,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      flush_n,
  input                                      pop_req_n,
  input                                      diag_n,
  input  [data_in_width-1:0]                 data_in,
  input  [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] rd_data,
  output                                     we_n,
  output                                     empty,
  output                                     almost_empty,
  output                                     half_full,
  output                                     almost_full,
  output                                     full,
  output                                     ram_full,
  output                                     error,
  output                                     part_wd,
  output [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] wr_data,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr,
  output [data_out_width-1:0]                data_out
);
  localparam integer W    = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N    = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K    = W / N;                       // subwords per RAM word
  localparam integer KW   = (K > 1) ? $clog2(K) : 1;
  localparam [0:0]   PACK = (data_in_width < data_out_width);
  localparam [0:0]   UNPK = (data_in_width > data_out_width);

  reg  [KW-1:0] sub;               // pack: subwords staged; unpack: subword read
  reg  [W-1:0]  stage;             // pack: staged subwords (unfilled = 0)
  wire          w_push_req_n, w_pop_req_n, w_empty, w_full;

  wire push  = ~push_req_n;
  wire flush = PACK & ~flush_n & (sub != 0);
  wire last  = (sub == K - 1);

  // Word-level requests to the plain controller.
  assign w_push_req_n = PACK ? ~(flush | (push & last)) : push_req_n;
  assign w_pop_req_n  = UNPK ? ~(~pop_req_n & (last | w_empty)) : pop_req_n;

  DW_fifoctl_s1_sf #(.depth(depth), .ae_level(ae_level), .af_level(af_level),
                     .err_mode(err_mode), .rst_mode(rst_mode)) u_ctl (
    .clk(clk), .rst_n(rst_n), .push_req_n(w_push_req_n), .pop_req_n(w_pop_req_n),
    .diag_n(diag_n), .we_n(we_n), .empty(w_empty), .almost_empty(almost_empty),
    .half_full(half_full), .almost_full(almost_full), .full(w_full), .error(error),
    .wr_addr(wr_addr), .rd_addr(rd_addr));

  wire wrote = ~we_n;

  // Subword positions (byte_order 0: first subword in the MSBs).
  wire [W-1:0] put_in;             // data_in placed at subword `sub`
  wire [W-1:0] put_first;          // data_in placed at subword 0
  wire [N-1:0] picked;             // subword `sub` of rd_data
  genvar j;
  generate
    for (j = 0; j < K; j = j + 1) begin : g_sub
      localparam integer P = (byte_order == 0) ? (K - 1 - j) : j;
      assign put_in[P*N +: N]    = (PACK && sub == j) ? data_in[N-1:0] : {N{1'b0}};
      assign put_first[P*N +: N] = (PACK && j == 0)   ? data_in[N-1:0] : {N{1'b0}};
    end
    if (UNPK) begin : g_pick
      wire [K*N-1:0] acc;                          // OR of the selected subword
      for (j = 0; j < K; j = j + 1) begin : g_p
        localparam integer P = (byte_order == 0) ? (K - 1 - j) : j;
        wire [N-1:0] sel = (sub == j) ? rd_data[P*N +: N] : {N{1'b0}};
        if (j == 0) begin : g_first
          assign acc[N-1:0] = sel;
        end else begin : g_next
          assign acc[j*N +: N] = acc[(j-1)*N +: N] | sel;
        end
      end
      assign picked = acc[(K-1)*N +: N];
    end else begin : g_nopick
      assign picked = rd_data[N-1:0];
    end
  endgenerate

  // Next state of the staging / subword logic.
  reg  [KW-1:0] sub_d;
  reg  [W-1:0]  stage_d;
  always @* begin
    sub_d = sub; stage_d = stage;
    if (PACK) begin
      if (flush) begin
        if (wrote) begin
          stage_d = push ? put_first : {W{1'b0}};
          sub_d   = push ? 1 : 0;
        end
      end else if (push) begin
        if (!last) begin
          stage_d = stage | put_in;
          sub_d   = sub + 1'b1;
        end else if (wrote) begin
          stage_d = {W{1'b0}};
          sub_d   = 0;
        end
      end
    end else if (UNPK) begin
      if (~pop_req_n & ~w_empty) sub_d = last ? 0 : sub + 1'b1;
    end
  end

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin sub <= {KW{1'b0}}; stage <= {W{1'b0}}; end
        else        begin sub <= sub_d;      stage <= stage_d;   end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin sub <= {KW{1'b0}}; stage <= {W{1'b0}}; end
        else        begin sub <= sub_d;      stage <= stage_d;   end
    end
  endgenerate

  assign wr_data  = PACK ? (flush ? stage : (stage | put_in)) : data_in;
  assign data_out = UNPK ? picked : rd_data[data_out_width-1:0];
  assign empty    = w_empty;
  assign ram_full = w_full;
  assign full     = PACK ? (w_full & last) : w_full;
  assign part_wd  = PACK & (sub != 0);
endmodule
