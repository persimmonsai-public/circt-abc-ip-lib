// Port-level properties of CW_sub_seq (flow/formal.py). Derived from the
// contract in rtl/cw/CW_sub_seq.v's header, doc/families/dp.md
// ("Library-defined behaviour", `_seq` rows and the CW_add_seq, CW_sub_seq
// row) and doc/ip/CW_sub_seq.md, not from the implementation: the only state
// here is ghost state rebuilt from the ports.
//   H1 start = 1 at an edge begins a new operation and aborts one in
//      progress; start wins over hold                       (dp.md "start/hold priority")
//   H2 hold = 1 freezes an operation in progress: no step at that edge
//                                                            (dp.md "hold")
//   H3 with hold low, an operation started at edge t completes after edge
//      t + num_cyc - 1 - early_start: L = num_cyc - 1 - early_start
//      steps                                                 (dp.md "latency")
//   H4 complete = 1 whenever no operation is in progress, including after
//      reset                                                 (dp.md "complete")
//   I  input_mode = 1: a/b registered at the start edge; 0: a/b read
//      directly, must be stable until complete (and while the result is
//      read with output_mode = 0), else the result is undefined
//                                                            (dp.md "input_mode")
//   O1 output_mode = 1: diff is a register loaded on completion, holding the
//      last result (0 after reset) during the next operation
//   O0 output_mode = 0: diff valid only while complete = 1 after an
//      operation                                             (dp.md "output_mode")
//   R  rst_mode 0 asynchronous, 1 synchronous, rst_n active low; reset clears
//      every register, so complete = 1 and diff = 0 after it
//                                                            (dp.md "rst_mode", IP page)
//   F  diff = a - b, unsigned, mod 2^a_width, b zero-extended or truncated to
//      a_width bits                                          (dp.md CW_add_seq/CW_sub_seq row)
// The input_mode = 0 stability rule is not assumed: a ghost flag records
// whether a/b stayed equal to the start-cycle values, and the result is only
// checked while it did (exactly where the contract makes it defined).
module CW_sub_seq_props #(parameter a_width = 3, parameter b_width = 3, parameter num_cyc = 3,
                          parameter rst_mode = 0, parameter input_mode = 1,
                          parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start,
  input [a_width-1:0] a,
  input [b_width-1:0] b,
  input complete,
  input [a_width-1:0] diff
);
  localparam integer L  = num_cyc - 1 - early_start;      // H3: steps per operation
  localparam integer BW = (a_width > b_width) ? a_width : b_width;

  // F: the documented result of operands x, y
  function [a_width-1:0] f(input [a_width-1:0] x, input [b_width-1:0] y);
    reg [BW-1:0] ye;
    begin
      ye = y;                                             // zero-extended ...
      f  = x - ye[a_width-1:0];                            // ... or truncated
    end
  endfunction

  reg         init = 1'b1;
  reg         busy = 1'b0;          // H4: an operation is in progress
  reg  [7:0]  rem  = 0;             // H2/H3: steps still to go
  reg  [a_width-1:0] ca = 0;        // I: operands of the operation
  reg  [b_width-1:0] cb = 0;
  reg         stab = 1'b1;          // I: operands stayed stable (input_mode 0)
  reg         done = 1'b0;          // O0: an operation completed, no start since
  reg         fresh = 1'b1;         // R: reset, no start since
  reg  [a_width-1:0] rg = 0;        // O1: ghost result register
  reg         rgk  = 1'b1;          // O1: its value is defined
  reg         ld   = 1'b0;          // O1: completion at the last edge

  wire same = (input_mode != 0) || (a == ca && b == cb);  // I: operands as captured now
  wire arst = (rst_mode == 0) && !rst_n;                  // R: asynchronous reset now
  wire fin  = busy && !start && !hold && rem == 1;        // H3: completes at this edge

  always @(posedge clk) begin
    init <= 1'b0;
    ld   <= 1'b0;
    if (!rst_n) begin                                     // R (both modes reset at the edge)
      busy <= 1'b0; rem <= 0; done <= 1'b0; fresh <= 1'b1; rg <= 0; rgk <= 1'b1;
    end else if (start) begin                             // H1
      busy <= 1'b1; rem <= L; ca <= a; cb <= b; stab <= 1'b1; done <= 1'b0; fresh <= 1'b0;
    end else begin
      if ((busy || done) && !same) stab <= 1'b0;          // I
      if (busy && !hold) begin                            // H2, H3
        rem <= rem - 1'b1;
        if (rem == 1) begin
          busy <= 1'b0; done <= 1'b1; ld <= 1'b1;
          rg <= f(ca, cb); rgk <= stab && same;           // O1
        end
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                             // start from reset
    if (!init) begin
      if (arst) begin                                     // R: asynchronous, visible at once
        assert(complete);
        assert(diff == 0);
      end else begin
        assert(complete == !busy);                        // H1-H4
        if (fresh) assert(diff == 0);                      // R
        if (output_mode != 0) begin
          if (rgk) assert(diff == rg);                     // O1, F
          if (!ld && $past(rst_n) && !$past(arst))
            assert(diff == $past(diff));                    // O1: holds between completions
        end else begin
          if (done && stab && same) assert(diff == f(ca, cb));  // O0, F
        end
      end
    end
    // reachability (non-vacuity)
    cover(rst_n && fin);
    cover(rst_n && fin && $past(busy && hold));                    // frozen, then completes
    cover(rst_n && start && busy && rem == 1);                     // abort at the last step
    cover(rst_n && done && complete && stab && same && diff != 0
          && (ca[a_width-1] ^ diff[a_width-1]));                      // a result whose MSB differs from a's
    cover(rst_n && busy && (output_mode == 0 || (rgk && rg != 0))); // last result held while busy
    cover(rst_n && done && $past(done) && $past(rst_n) && !$past(start)); // result stays readable
  end
endmodule
