// DW_asymfifoctl_s1_df -- DW_asymfifoctl_s1_sf with dynamic flags: the
// almost_empty / almost_full levels come from the ae_level and af_thresh
// ports (ceil(log2 depth) bits) instead of parameters, through
// DW_fifoctl_s1_df: almost_empty = n <= ae_level, almost_full =
// n >= af_thresh, n counted in RAM words. Everything else (pack / unpack,
// flush_n, part_wd, ram_full, byte_order, errors, resets) as
// DW_asymfifoctl_s1_sf; see that file.
module DW_asymfifoctl_s1_df #(parameter data_in_width = 8, parameter data_out_width = 16,
                              parameter depth = 8, parameter err_mode = 1,
                              parameter rst_mode = 1, parameter byte_order = 0) (
  input                                      clk,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      flush_n,
  input                                      pop_req_n,
  input                                      diag_n,
  input  [data_in_width-1:0]                 data_in,
  input  [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] rd_data,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] af_thresh,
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

  DW_fifoctl_s1_df #(.depth(depth), .err_mode(err_mode), .rst_mode(rst_mode)) u_ctl (
    .clk(clk), .rst_n(rst_n), .push_req_n(w_push_req_n), .pop_req_n(w_pop_req_n),
    .diag_n(diag_n), .ae_level(ae_level), .af_thresh(af_thresh), .we_n(we_n), .empty(w_empty), .almost_empty(almost_empty),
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
