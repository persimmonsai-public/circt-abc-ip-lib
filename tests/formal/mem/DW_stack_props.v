// Port-level properties of DW_stack (flow/formal.py). Derived from the
// contract in rtl/dw/DW_stack.v's and rtl/dw/DW_stackctl.v's headers,
// doc/families/mem.md ("Single-clock FIFOs and stacks", DW_stackctl /
// DW_stack row) and doc/ip/DW_stack.md; not from the implementation. The
// only state here is ghost state rebuilt from the ports.
//   S1 a push is accepted unless full; a pop is accepted unless empty or a
//      push is requested in the same cycle (push wins, the pop request is
//      then ignored, even when the push itself is refused)  -> ghost count n
//   S2 empty = (n == 0), full = (n == depth)
//   S3 error = push while full, or pop (without a push) while empty;
//      err_mode 0 latched until reset, 1 that cycle only; registered (seen
//      the cycle after)
//   S4 data_out = the top word while not empty (LIFO order, no loss, no
//      corruption): one arbitrary accepted push is tracked; the words pushed
//      above it are counted, and whenever none is, data_out shows it
//   reset (rst_n low) empties the stack and clears error (rst_mode 0..3; the
//   memory reset of rst_mode 0, 1 is not observable: data_out is a
//   don't-care when empty)
module DW_stack_props #(parameter width = 8, parameter depth = 8,
                        parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n,
  input [width-1:0] data_in,
  input empty, full, error,
  input [width-1:0] data_out
);
  localparam integer CW = $clog2(depth + 1);
  reg             init = 1'b1;
  reg [CW-1:0]    n = 0;                      // ghost word count (S1)
  reg             err_g = 1'b0;               // ghost error (S3)
  reg             trk = 1'b0;                 // tracking a word (S4)
  reg [CW-1:0]    above = 0;                  // words pushed on top of it
  reg [width-1:0] tw = 0;                     // its data
  (* anyseq *) wire pick;                     // which push gets tracked

  wire push   = !push_req_n && n != depth;                          // S1
  wire pop    = !pop_req_n && push_req_n && n != 0;
  wire errnow = (!push_req_n && n == depth) || (!pop_req_n && push_req_n && n == 0); // S3

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin
      n <= 0; err_g <= 1'b0; trk <= 1'b0;
    end else begin
      n     <= n + push - pop;
      err_g <= (err_mode == 1) ? errnow : (err_g | errnow);
      if (trk) begin                                                // S4
        if (push) above <= above + 1'b1;
        if (pop) begin
          if (above == 0) trk <= 1'b0; else above <= above - 1'b1;
        end
      end else if (push && pick) begin
        trk <= 1'b1; tw <= data_in; above <= 0;
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    if (!init && rst_n) begin
      assert(n <= depth);
      assert(empty == (n == 0));                                    // S2
      assert(full  == (n == depth));
      assert(error == err_g);                                       // S3
      if (trk && above == 0) assert(!empty && data_out == tw);      // S4
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && error && $past(rst_n));
    if (depth > 1) cover(rst_n && !init && !push_req_n && !pop_req_n && n != 0 && n != depth);
    cover(rst_n && trk && above == depth - 1);
    cover(rst_n && trk && above == 0 && $past(trk && above == 1) && n > 1);
  end
endmodule
