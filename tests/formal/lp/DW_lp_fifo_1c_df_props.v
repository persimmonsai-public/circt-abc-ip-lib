// Port-level properties of DW_lp_fifo_1c_df (flow/formal.py). Derived
// from the contract in rtl/dw/DW_lp_fifo_1c_df.v's header, the three
// DW_lp_fifo_1c_df rows of doc/families/lp.md ("data path", "flags",
// "error, resets") and doc/ip/DW_lp_fifo_1c_df.md, not from the
// implementation: the only state here is ghost state rebuilt from the ports.
//   C1 (data path) push accepted when not full, or when full with a pop;
//      pop accepted when not empty                        -> ghost count n
//   C2 (flags) word_cnt = n; empty = n == 0, full = n == depth,
//      half_full = n >= (depth+1)/2
//   C3 (flags) almost_empty / almost_full are registers, recomputed only at
//      an edge where n changes (an accepted push without a pop, or the
//      reverse) or level_change = 1, from the next n and the ae_level /
//      af_level ports at that edge; otherwise they hold:
//        almost_empty = n <= ae_level
//        almost_full  = n >= depth - af_level (af_from_top = 1),
//                       n >= af_level         (af_from_top = 0)
//   C4 (error) push while full without a pop, or pop while empty; latched
//      until reset / init (err_mode 0, 1), that cycle only (2); seen the
//      cycle after the offending request
//   C5 (data path) first-word fall-through: data_out = the oldest word while
//      not empty, no read latency (FIFO order, no loss, no corruption): one
//      arbitrary accepted push is tracked to the head; undefined while empty
//   C6 (resets) rst_n (rst_mode 0 async, 1 sync) and init_n (sync), both
//      active low, empty the FIFO: almost_empty = 1, almost_full = 0,
//      error = 0. mem_mode, arch_type, ram_re_ext are ignored (the same
//      properties hold for every value)
module DW_lp_fifo_1c_df_props #(parameter width = 8, parameter depth = 8,
                                parameter mem_mode = 3, parameter arch_type = 1,
                                parameter af_from_top = 1, parameter ram_re_ext = 0,
                                parameter err_mode = 0, parameter rst_mode = 0) (
  input                        clk, rst_n, init_n,
  input [$clog2(depth+1)-1:0]  ae_level, af_level,
  input                        level_change, push_n,
  input [width-1:0]            data_in,
  input                        pop_n,
  input [width-1:0]            data_out,
  input [$clog2(depth+1)-1:0]  word_cnt,
  input                        empty, almost_empty, half_full, almost_full, full, error
);
  localparam integer CW = $clog2(depth + 1);
  reg          init = 1'b1;
  reg [CW-1:0] n = 0;                         // ghost word count (C1)
  reg          err_g = 1'b0;                  // ghost error (C4)
  reg          ae_g = 1'b1, af_g = 1'b0;      // ghost almost flags (C3)
  reg          trk = 1'b0;                    // tracking a word (C5)
  reg [CW-1:0] pos = 0;                       // words ahead of it
  reg [width-1:0] tw = 0;                     // its data
  (* anyseq *) wire pick;                     // which push gets tracked

  wire pop    = !pop_n && n != 0;                                       // C1
  wire push   = !push_n && (n != depth || pop);
  wire errnow = (!push_n && n == depth && pop_n) || (!pop_n && n == 0); // C4
  wire [CW-1:0] nn = n + push - pop;                                    // next n
  wire upd    = (push != pop) || level_change;                          // C3
  wire ae_now = nn <= ae_level;
  wire af_now = af_from_top ? (nn + af_level >= depth)                 // n >= depth - af_level
                            : (nn >= af_level);

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n || !init_n) begin                                        // C6
      n <= 0; err_g <= 1'b0; ae_g <= 1'b1; af_g <= 1'b0; trk <= 1'b0;
    end else begin
      n     <= nn;
      err_g <= (err_mode == 2) ? errnow : (err_g | errnow);
      if (upd) begin ae_g <= ae_now; af_g <= af_now; end
      if (trk && pop) begin
        if (pos == 0) trk <= 1'b0; else pos <= pos - 1'b1;
      end
      if (push && pick && !trk) begin
        trk <= 1'b1; tw <= data_in; pos <= n - pop;
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    if (!init && rst_n) begin
      assert(word_cnt     == n);                                      // C2
      assert(empty        == (n == 0));
      assert(full         == (n == depth));
      assert(half_full    == (n >= (depth + 1) / 2));
      assert(almost_empty == ae_g);                                   // C3
      assert(almost_full  == af_g);
      assert(error        == err_g);                                  // C4
      if (trk && pos == 0) assert(!empty && data_out == tw);          // C5
      assert(n <= depth);
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && error && $past(rst_n && init_n));
    cover(rst_n && almost_full && !full);
    cover(rst_n && almost_empty && !empty);
    // a flag holding a value the current n and level would not give (C3)
    cover(rst_n && almost_empty != (n <= ae_level));
    cover(rst_n && almost_full != (af_from_top ? (n + af_level >= depth) : (n >= af_level)));
    // a flag changed by level_change alone
    cover(rst_n && $past(rst_n && init_n && level_change && push_n && pop_n)
          && almost_full != $past(almost_full));
    // init_n empties a non-empty FIFO
    cover(rst_n && empty && $past(rst_n && !init_n && !empty));
    cover(rst_n && trk && pos == depth - 1);
    cover(rst_n && trk && pos == 0 && $past(trk && pos == 1));
  end
endmodule
