// Port-level properties of DW_asymfifo_s1_df (flow/formal.py). Derived
// from the contract in rtl/dw/DW_asymfifo_s1_df.v's and
// rtl/dw/DW_asymfifoctl_s1_sf.v's headers, doc/families/mem.md ("Asymmetric
// FIFOs": the _df pair differs only in the levels; DW_fifoctl_s1_sf /
// DW_fifoctl_s1_df in "Single-clock FIFOs and stacks") and
// doc/ip/DW_asymfifo_s1_df.md; not from the implementation. The only
// state here is ghost state rebuilt from the ports.
// W = RAM word = max(widths), N = min(widths), K = W / N.
//   A1 counting in RAM words: a RAM write request is accepted when n < depth
//      or a word pop happens in the same cycle; a word pop happens on a pop
//      request while n > 0 (unpack: only the K-th subword pop)  -> ghost n
//   A2 flags from n: empty n == 0, almost_empty n <= ae_level (port),
//      half_full n >= (depth+1)/2, almost_full n >= af_thresh (port),
//      ram_full n == depth; the level ports may change every cycle
//   A3 refused writes: a RAM write while ram_full without a word pop is
//      refused and is an error, like a pop while empty; err_mode 0, 1 latch
//      until reset, 2 that cycle only; error is seen the cycle after
//   A4 pack (data_in narrower): K pushes fill the staging register, the K-th
//      push writes the word; flush_n = 0 with subwords staged writes the
//      partial word with unfilled subwords 0, and a push in the same cycle
//      becomes subword 0 of the next word; part_wd = subwords staged;
//      full = ram_full and K-1 subwords staged
//   A5 unpack (data_in wider): a push writes the whole word; data_out = the
//      current subword of the oldest word;
//      each pop advances one subword, the K-th pop releases the word;
//      full = ram_full, part_wd = 0, flush_n ignored
//   A6 equal widths: plain DW_fifoctl_s1_sf (flush_n ignored, part_wd = 0)
//   A7 byte_order 0: subword j at bits [(K-1-j)*N +: N]; 1: at [j*N +: N]
//   A8 data integrity (data_out valid while !empty): an arbitrary accepted
//      subword (or an unfilled, zeroed subword of a flushed word; unpack: an
//      arbitrary pushed word) is tracked through the staging register and the
//      RAM; when its word is the oldest, data_out shows it: pack / equal widths
//      at its subword position (A7), unpack as subword s of it (A5, A7), where
//      s = the subwords of the oldest word already popped
//   reset (rst_n low): empty, nothing staged, error cleared; diag_n ignored
//   Refused flush (ram_full, no pop): the contract does not say what happens
//   to a push in the same cycle; read here as "the cycle has no effect except
//   the error" (staging unchanged, the push not taken).
module DW_asymfifo_s1_df_props #(parameter data_in_width = 8, parameter data_out_width = 16,
                                 parameter depth = 8, parameter err_mode = 1,
                                 parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd,
  input [data_out_width-1:0] data_out
);
  localparam integer W    = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N    = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K    = W / N;
  localparam integer KB   = $clog2(K + 1);
  localparam integer CW   = $clog2(depth + 1);
  localparam         PACK = data_in_width < data_out_width;
  localparam         UNPK = data_in_width > data_out_width;

  // subword j's bit offset in a RAM word (A7)
  function integer off(input integer j);
    off = ((byte_order == 0) ? (K - 1 - j) : j) * N;
  endfunction

  reg          init = 1'b1;
  reg [CW-1:0] n = 0;            // ghost RAM word count (A1)
  reg [KB-1:0] s = 0;            // pack: subwords staged; unpack: subwords popped (A4, A5)
  reg          err_g = 1'b0;     // ghost error (A3)
  reg [1:0]    tst = 0;          // tracked item: 0 none, 1 staged, 2 in the RAM (A8)
  reg [KB-1:0] tj = 0;           // pack: its subword index
  reg [W-1:0]  tv = 0;           // its value (pack: low N bits)
  reg [CW-1:0] pos = 0;          // RAM words ahead of it
  (* anyseq *) wire pick;        // which item gets tracked
  (* anyseq *) wire [KB-1:0] jsel;  // which unfilled subword of a flush

  wire push   = !push_req_n;
  wire popr   = !pop_req_n;
  wire flush  = PACK && !flush_n && s != 0;                         // A4
  wire wpop   = popr && n != 0 && (!UNPK || s == K - 1);            // A1, A5
  wire wreq   = UNPK ? push : (flush || (push && s == K - 1));      // A4, A5, A6
  wire wacc   = wreq && (n != depth || wpop);                       // A1
  wire errnow = (wreq && !wacc) || (popr && n == 0);                // A3

  // the tracked item's subword of data_out (pack / equal), and the subword s
  // of the tracked word (unpack)
  wire [W-1:0] dsh = data_out >> off(tj);
  wire [W-1:0] tsel = tv >> off(s);

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin
      n <= 0; s <= 0; err_g <= 1'b0; tst <= 0;
    end else begin
      n     <= n + wacc - wpop;
      err_g <= (err_mode == 2) ? errnow : (err_g | errnow);
      if (PACK) begin                                               // A4
        if (flush) begin
          if (wacc) s <= push ? 1 : 0;
        end else if (push) begin
          if (s != K - 1) s <= s + 1'b1;
          else if (wacc)  s <= 0;
        end
      end else if (UNPK) begin                                      // A5
        if (popr && n != 0) s <= (s == K - 1) ? 0 : s + 1'b1;
      end
      // A8: the tracked item
      if (tst == 1 && wacc) begin
        tst <= 2; pos <= n - wpop;
      end
      if (tst == 2 && wpop) begin
        if (pos == 0) tst <= 0; else pos <= pos - 1'b1;
      end
      if (tst == 0 && pick) begin
        if (UNPK) begin
          if (wacc) begin tst <= 2; tv <= data_in; pos <= n - wpop; end
        end else if (flush) begin
          if (wacc && push && jsel == 0) begin tst <= 1; tj <= 0; tv <= data_in; end
          else if (wacc && jsel >= s && jsel < K) begin
            tst <= 2; tj <= jsel; tv <= 0; pos <= n - wpop;
          end
        end else if (push) begin
          if (s != K - 1) begin tst <= 1; tj <= s; tv <= data_in; end
          else if (wacc) begin tst <= 2; tj <= s; tv <= data_in; pos <= n - wpop; end
        end
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    if (!init && rst_n) begin
      assert(n <= depth && s < K);
      assert(empty        == (n == 0));                             // A2
      assert(almost_empty == (n <= ae_level));
      assert(half_full    == (n >= (depth + 1) / 2));
      assert(almost_full  == (n >= af_thresh));
      assert(ram_full     == (n == depth));
      assert(full         == (n == depth && (!PACK || s == K - 1))); // A4, A5
      assert(part_wd      == (PACK && s != 0));
      assert(error        == err_g);                                // A3
      if (tst == 2 && pos == 0) begin                               // A8
        assert(!empty);
        if (UNPK) assert(data_out == tsel[N-1:0]);
        else      assert(dsh[N-1:0] == tv[N-1:0]);
      end
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && almost_full && almost_empty && !empty && !ram_full);
    cover(rst_n && error && $past(rst_n));
    cover(rst_n && !init && wreq && !wacc);
    cover(rst_n && tst == 2 && pos == depth - 1);
    cover(rst_n && tst == 2 && pos == 0 && $past(tst == 2 && pos == 1));
    if (PACK) begin
      cover(rst_n && ram_full && !full);
      cover(rst_n && part_wd && !empty);
      cover(rst_n && !init && flush && wacc && push);
      cover(rst_n && tst == 2 && pos == 0 && tv == 0 && tj == K - 1 && $past(tst == 2 && pos == 1 && tj == K - 1));
    end
    if (UNPK) cover(rst_n && tst == 2 && pos == 0 && s == K - 1 && ram_full);
  end
endmodule
