// Port-level properties of DW_fifo_s1_sf (flow/formal.py). Derived from
// the contract in rtl/dw/DW_fifo_s1_sf.v's header and doc/compatibility.md,
// not from the implementation: the only state here is ghost state rebuilt
// from the ports.
//   C1 push accepted when not full, or when full with a pop; pop accepted
//      when not empty                                  -> ghost count n
//   C2 empty = n == 0, full = n == depth, almost_empty = n <= ae_level,
//      almost_full = n >= depth - af_level, half_full = n >= (depth+1)/2
//   C3 error = push while full without a pop, or pop while empty; latched
//      until reset (err_mode 0, 1) or that cycle only (2); seen the cycle
//      after the offending request
//   C4 data_out = the oldest word while not empty (FIFO order, no loss, no
//      corruption): one arbitrary accepted push is tracked to the head
//   reset (rst_n low) empties the FIFO and clears error
module DW_fifo_s1_sf_props #(parameter width = 8, parameter depth = 4,
                             parameter ae_level = 1, parameter af_level = 1,
                             parameter err_mode = 0, parameter rst_mode = 0) (
  input             clk, rst_n, push_req_n, pop_req_n, diag_n,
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

  wire pop    = !pop_req_n && n != 0;
  wire push   = !push_req_n && (n != depth || pop);
  wire errnow = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0);

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin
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
    assume(diag_n);                           // the contract: tie high
    if (!init && rst_n) begin
      assert(empty        == (n == 0));                       // C2
      assert(full         == (n == depth));
      assert(almost_empty == (n <= ae_level));
      assert(almost_full  == (n >= depth - af_level));
      assert(half_full    == (n >= (depth + 1) / 2));
      assert(error        == err_g);                          // C3
      if (trk && pos == 0) assert(!empty && data_out == tw);  // C4
      assert(n <= depth);
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && error && $past(rst_n));
    cover(rst_n && trk && pos == depth - 1);
    cover(rst_n && trk && pos == 0 && $past(trk && pos == 1));
  end
endmodule
