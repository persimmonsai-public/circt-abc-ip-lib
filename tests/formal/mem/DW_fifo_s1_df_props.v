// Port-level properties of DW_fifo_s1_df (flow/formal.py). Derived from
// the contract in rtl/dw/DW_fifo_s1_df.v's header, doc/families/mem.md
// ("Single-clock FIFOs and stacks": the DW_fifoctl_s1_df / DW_fifo_s1_df row,
// otherwise as DW_fifoctl_s1_sf / DW_fifo_s1_sf) and doc/ip/DW_fifo_s1_df.md,
// not from the implementation: the only state here is ghost state rebuilt
// from the ports.
//   C1 push accepted when not full, or when full with a pop; pop accepted
//      when not empty                                     -> ghost count n
//   C2 empty = n == 0, half_full = n >= (depth+1)/2, full = n == depth;
//      dynamic levels from the ports (combinational in n and the port):
//      almost_empty = n <= ae_level, almost_full = n >= af_thresh
//   C3 error = push while full without a pop, or pop while empty; latched
//      until reset (err_mode 0, 1), that cycle only (2); seen the cycle after
//      the offending request
//   C4 data_out = the oldest word while not empty (FIFO order, no loss, no
//      corruption): one arbitrary accepted push is tracked to the head;
//      data_out while empty is not specified
//   C5 rst_n low (rst_mode 0..3) empties the FIFO and clears error; whether
//      the memory is reset (rst_mode 0, 1) is not visible at the ports, since
//      data_out is a don't-care while empty; diag_n is ignored (tied high)
module DW_fifo_s1_df_props #(parameter width = 8, parameter depth = 4,
                             parameter err_mode = 0, parameter rst_mode = 0) (
  input             clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input [width-1:0] data_in,
  input             empty, almost_empty, half_full, almost_full, full, error,
  input [width-1:0] data_out
);
  localparam integer CW = $clog2(depth + 1);
  reg          init = 1'b1;
  reg [CW-1:0] n = 0;                         // ghost word count (C1)
  reg          err_g = 1'b0;                  // ghost error (C3)
  reg          trk = 1'b0;                    // tracking a word (C4)
  reg [CW-1:0] pos = 0;                       // words ahead of it
  reg [width-1:0] tw = 0;                     // its data
  (* anyseq *) wire pick;                     // which push gets tracked

  wire pop    = !pop_req_n && n != 0;                                   // C1
  wire push   = !push_req_n && (n != depth || pop);
  wire errnow = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0); // C3

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin                                                   // C5
      n <= 0; err_g <= 1'b0; trk <= 1'b0;
    end else begin
      n     <= n + push - pop;
      err_g <= (err_mode == 2) ? errnow : (err_g | errnow);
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
    assume(diag_n);                           // C5: the contract ties it high
    if (!init && rst_n) begin
      assert(empty        == (n == 0));                               // C2
      assert(full         == (n == depth));
      assert(half_full    == (n >= (depth + 1) / 2));
      assert(almost_empty == (n <= ae_level));
      assert(almost_full  == (n >= af_thresh));
      assert(error        == err_g);                                  // C3
      if (trk && pos == 0) assert(!empty && data_out == tw);          // C4
      assert(n <= depth);
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && almost_full && !full && $past(rst_n && !almost_full && !full)
          && n == $past(n));                     // almost_full moved by af_thresh alone
    cover(rst_n && almost_empty && !empty && n == ae_level);          // ae boundary
    cover(rst_n && error && $past(rst_n));
    cover(rst_n && trk && pos == depth - 1);
    cover(rst_n && trk && pos == 0 && $past(trk && pos == 1));
    cover(rst_n && trk && pos == 0 && full && !push_req_n && !pop_req_n);
  end
endmodule
