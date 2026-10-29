// Port-level properties of DW_sqrt_seq (flow/formal.py). Derived from the
// contract in rtl/dw/DW_sqrt_seq.v's header, doc/families/dp.md
// ("Library-defined behaviour", `_seq` rows) and doc/ip/DW_sqrt_seq.md, not
// from the implementation: the only state here is ghost state rebuilt from
// the ports.
//   H1 start = 1 at an edge begins a new operation and aborts one in
//      progress; start wins over hold                       (dp.md "start/hold priority")
//   H2 hold = 1 freezes an operation in progress: no step at that edge
//                                                            (dp.md "hold")
//   H3 with hold low, an operation started at edge t completes after edge
//      t + num_cyc - 1 - early_start: L = num_cyc - 1 - early_start
//      steps                                                 (dp.md "latency")
//   H4 complete = 1 whenever no operation is in progress, including after
//      reset                                                 (dp.md "complete")
//   I  input_mode = 1: a registered at the start edge; 0: a read
//      directly, must be stable until complete (and while the result is
//      read with output_mode = 0), else the result is undefined
//                                                            (dp.md "input_mode")
//   O1 output_mode = 1: root is a register loaded on completion, holding
//      the last result (0 after reset) during the next operation
//   O0 output_mode = 0: root valid only while complete = 1 after an
//      operation                                             (dp.md "output_mode")
//   R  rst_mode 0 asynchronous, 1 synchronous, rst_n active low; after reset
//      complete = 1 and root = 0                          (dp.md "rst_mode", header)
//   F  root = floor(sqrt(a)) of the operand of the operation; tc_mode = 1
//      takes the root of |a|: root^2 <= m < (root+1)^2, m = a or |a|
//                                                            (header, dp.md "tc_mode = 1, a < 0")
// The input_mode = 0 stability rule is not assumed: a ghost flag records
// whether a stayed equal to the start-cycle values, and the result is only
// checked while it did (exactly where the contract makes it defined).
module DW_sqrt_seq_props #(parameter width = 6, parameter tc_mode = 0,
                           parameter num_cyc = 3, parameter rst_mode = 0,
                           parameter input_mode = 1, parameter output_mode = 1,
                           parameter early_start = 0) (
  input clk, rst_n, hold, start,
  input [width-1:0] a,
  input complete,
  input [(width+1)/2-1:0] root
);
  localparam integer R = (width + 1) / 2;
  localparam integer W = width + 2;
  localparam integer L = num_cyc - 1 - early_start;       // H3: steps per operation

  // F: the documented result of operand x
  // (a predicate on the operand and the root, not a square-root algorithm)
  function ok(input [width-1:0] x, input [R-1:0] r);
    reg [W-1:0] m, r0, r1;
    begin
      m  = (tc_mode != 0 && x[width-1]) ? {2'b00, -x} : {2'b00, x};  // -x of 10..0 is 2^(width-1)
      r0 = r;
      r1 = r0 + 1'b1;
      ok = (r0 * r0 <= m) && (r1 * r1 > m);
    end
  endfunction

  reg         init = 1'b1;
  reg         busy = 1'b0;          // H4: an operation is in progress
  reg  [7:0]  rem  = 0;             // H2/H3: steps still to go
  reg  [width-1:0] ca = 0;          // I: operand of the operation
  reg         stab = 1'b1;          // I: operands stayed stable (input_mode 0)
  reg         done = 1'b0;          // O0: an operation completed, no start since
  reg         fresh = 1'b1;         // R: reset, no start since
  reg  [width-1:0] rga = 0;         // O1: operand of the result in the register
  reg         rgz  = 1'b1;          // O1: the register holds its reset value 0
  reg         rgk  = 1'b1;          // O1: its value is defined
  reg         ld   = 1'b0;          // O1: completion at the last edge

  wire same = (input_mode != 0) || (a == ca);  // I: operands as captured now
  wire arst = (rst_mode == 0) && !rst_n;                  // R: asynchronous reset now
  wire fin  = busy && !start && !hold && rem == 1;        // H3: completes at this edge

  always @(posedge clk) begin
    init <= 1'b0;
    ld   <= 1'b0;
    if (!rst_n) begin                                     // R (both modes reset at the edge)
      busy <= 1'b0; rem <= 0; done <= 1'b0; fresh <= 1'b1; rgz <= 1'b1; rgk <= 1'b1;
    end else if (start) begin                             // H1
      busy <= 1'b1; rem <= L; ca <= a; stab <= 1'b1; done <= 1'b0; fresh <= 1'b0;
    end else begin
      if ((busy || done) && !same) stab <= 1'b0;          // I
      if (busy && !hold) begin                            // H2, H3
        rem <= rem - 1'b1;
        if (rem == 1) begin
          busy <= 1'b0; done <= 1'b1; ld <= 1'b1;
          rga <= ca; rgz <= 1'b0; rgk <= stab && same;           // O1
        end
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                             // start from reset
    if (!init) begin
      if (arst) begin                                     // R: asynchronous, visible at once
        assert(complete);
        assert(root == 0);
      end else begin
        assert(complete == !busy);                        // H1-H4
        if (fresh) assert(root == 0);                  // R
        if (output_mode != 0) begin
          if (rgz) assert(root == 0);                     // O1: 0 after reset
          else if (rgk) assert(ok(rga, root));            // O1, F
          if (!ld && $past(rst_n) && !$past(arst))
            assert(root == $past(root));            // O1: holds between completions
        end else begin
          if (done && stab && same) assert(ok(ca, root));       // O0, F
        end
      end
    end
    // reachability (non-vacuity)
    cover(rst_n && fin);
    cover(rst_n && fin && $past(busy && hold));                    // frozen, then completes
    cover(rst_n && start && busy && rem == 1);                     // abort at the last step
    cover(rst_n && done && complete && stab && same && root != 0
          && ca[width-1] == (tc_mode != 0));                       // a (negative) operand's root read
    cover(rst_n && busy && (output_mode == 0 || (rgk && !rgz && root != 0))); // last result held while busy
    cover(rst_n && done && $past(done) && $past(rst_n) && !$past(start)); // result stays readable
  end
endmodule
