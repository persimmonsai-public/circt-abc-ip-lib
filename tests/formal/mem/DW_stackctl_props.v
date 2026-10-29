// Port-level properties of DW_stackctl (flow/formal.py). Derived from the
// contract in rtl/dw/DW_stackctl.v's header, doc/families/mem.md ("Single-
// clock FIFOs and stacks", DW_stackctl row) and doc/ip/DW_stackctl.md; not
// from the implementation. The only state here is ghost state rebuilt from
// the ports.
//   S1 a push is accepted unless full; a pop is accepted unless empty or a
//      push is requested in the same cycle (push wins, the pop request is
//      then ignored, even when the push itself is refused)  -> ghost count n
//   S2 empty = (n == 0), full = (n == depth)
//   S3 error = push while full, or pop (without a push) while empty;
//      err_mode 0 latched until reset, 1 that cycle only; registered (seen
//      the cycle after)
//   S4 we_n low exactly in a cycle whose push is accepted
//   S5 wr_addr = n, held at depth-1 when full
//   S6 rd_addr = n-1 (the top), 0 when empty
//   reset (rst_n low) empties the stack and clears error
module DW_stackctl_props #(parameter depth = 8, parameter err_mode = 0,
                           parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n,
  input we_n, empty, full, error,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr
);
  localparam integer CW = $clog2(depth + 1);
  reg          init = 1'b1;
  reg [CW-1:0] n = 0;                         // ghost word count (S1)
  reg          err_g = 1'b0;                  // ghost error (S3)

  wire push   = !push_req_n && n != depth;                          // S1
  wire pop    = !pop_req_n && push_req_n && n != 0;
  wire errnow = (!push_req_n && n == depth) || (!pop_req_n && push_req_n && n == 0); // S3

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin
      n <= 0; err_g <= 1'b0;
    end else begin
      n     <= n + push - pop;
      err_g <= (err_mode == 1) ? errnow : (err_g | errnow);
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    if (!init && rst_n) begin
      assert(n <= depth);
      assert(empty == (n == 0));                                    // S2
      assert(full  == (n == depth));
      assert(error == err_g);                                       // S3
      assert(we_n  == !push);                                       // S4
      assert(wr_addr == ((n == depth) ? depth - 1 : n));            // S5
      assert(rd_addr == ((n == 0) ? 0 : n - 1));                    // S6
    end
    // reachability (non-vacuity)
    cover(rst_n && full);
    cover(rst_n && error && $past(rst_n));
    if (depth > 1) cover(rst_n && !init && !push_req_n && !pop_req_n && n != 0 && n != depth);
    cover(rst_n && !init && !push_req_n && !pop_req_n && n == depth);
    cover(!init && !error && $past(error));   // cleared (err_mode 1: next cycle; 0: by reset)
  end
endmodule
