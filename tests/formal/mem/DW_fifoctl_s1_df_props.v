// Port-level properties of DW_fifoctl_s1_df (flow/formal.py). Derived
// from the contract in rtl/dw/DW_fifoctl_s1_df.v's header, doc/families/mem.md
// ("Single-clock FIFOs and stacks": the DW_fifoctl_s1_df row, otherwise as
// DW_fifoctl_s1_sf) and doc/ip/DW_fifoctl_s1_df.md, not from the
// implementation: the only state here is ghost state rebuilt from the ports.
//   C1 push accepted when not full, or when full with a pop; pop accepted
//      when not empty                                     -> ghost count n
//   C2 we_n is combinational: low exactly in a cycle whose push is accepted
//   C3 empty = n == 0, half_full = n >= (depth+1)/2, full = n == depth;
//      dynamic levels from the ports, same cycle (combinational in n and the
//      port): almost_empty = n <= ae_level, almost_full = n >= af_thresh
//   C4 error = push while full without a pop, or pop while empty; latched
//      until reset (err_mode 0, 1), that cycle only (2); seen the
//      cycle after the offending request
//   C5 wr_addr = the next write slot, rd_addr = the oldest word, for an
//      external RAM (an address >= depth would be dropped / read 0, so a
//      slot is < depth). One arbitrary accepted push is tracked by the slot
//      it was written to: no later accepted push writes that slot while the
//      word is stored, and after exactly the pops of the words ahead of it
//      rd_addr points at it (FIFO order, no loss, no overwrite)
//   C6 rst_n low empties the FIFO and clears error; diag_n is ignored (tied
//      high, as the contract asks)
module DW_fifoctl_s1_df_props #(parameter depth = 4, parameter err_mode = 0,
                                parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input we_n, empty, almost_empty, half_full, almost_full, full, error,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);
  reg          init = 1'b1;
  reg [CW-1:0] n = 0;                         // ghost word count (C1)
  reg          err_g = 1'b0;                  // ghost error (C4)
  reg          trk = 1'b0;                    // tracking a word (C5)
  reg [CW-1:0] pos = 0;                       // words ahead of it
  reg [AW-1:0] ta = 0;                        // the slot it was written to
  (* anyseq *) wire pick;                     // which push gets tracked

  wire pop    = !pop_req_n && n != 0;                                   // C1
  wire push   = !push_req_n && (n != depth || pop);
  wire errnow = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0); // C4

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin                                                   // C6
      n <= 0; err_g <= 1'b0; trk <= 1'b0;
    end else begin
      n     <= n + push - pop;
      err_g <= (err_mode == 2) ? errnow : (err_g | errnow);
      if (trk && pop) begin
        if (pos == 0) trk <= 1'b0; else pos <= pos - 1'b1;
      end
      if (push && pick && !trk) begin
        trk <= 1'b1; ta <= wr_addr; pos <= n - pop;
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    assume(diag_n);                           // C6: the contract ties it high
    if (!init && rst_n) begin
      assert(we_n         == !push);                                  // C2
      assert(empty        == (n == 0));                               // C3
      assert(full         == (n == depth));
      assert(almost_empty == (n <= ae_level));
      assert(almost_full  == (n >= af_thresh));
      assert(half_full    == (n >= (depth + 1) / 2));
      assert(error        == err_g);                                  // C4
      if (push) assert(wr_addr < depth);                              // C5
      if (n != 0) assert(rd_addr < depth);
      // the tracked slot is not overwritten while its word is stored (a
      // push in the cycle the word itself is popped may reuse the slot)
      if (trk && push && !(pos == 0 && pop)) assert(wr_addr != ta);
      if (trk && pos == 0) assert(rd_addr == ta);
      assert(n <= depth);
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && almost_full && !full && $past(rst_n && !almost_full && !full)
          && n == $past(n));                     // almost_full moved by af_thresh alone
    cover(rst_n && almost_empty && !empty && n == ae_level);   // ae boundary
    cover(rst_n && error && $past(rst_n));
    cover(rst_n && !we_n && full && !pop_req_n);         // push into full with pop
    cover(rst_n && trk && pos == depth - 1);
    cover(rst_n && trk && pos == 0 && $past(trk && pos == 1));
    cover(rst_n && trk && pos == 0 && pop && push);      // slot reuse case
  end
endmodule
