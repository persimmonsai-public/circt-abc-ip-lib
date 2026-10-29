// Port-level properties of DW_fp_div_seq (flow/formal.py). Derived from
// the contract in rtl/dw/DW_fp_div_seq.v's header, doc/families/fp.md
// ("div_seq" under the library-defined results) and doc/ip/DW_fp_div_seq.md,
// not from the implementation: the only state here is ghost state rebuilt
// from the ports, plus a DW_fp_div instance as the reference for the value
// (that block has its own exact spec check; this checks the sequencing).
//   H1 start = 1 at an edge begins a new operation and aborts one in
//      progress (there is no hold input)                    (fp.md div_seq, header)
//   H3 an operation started at edge t completes after edge
//      t + num_cyc - 1 - early_start: L = num_cyc - 1 - early_start steps
//   H4 complete = 1 whenever no operation is in progress, also after reset
//   I  input_mode = 1: a, b and rnd registered at the start edge; 0: read
//      directly, must stay stable until complete (and while z is read with
//      output_mode = 0)
//   O1 output_mode = 1: z/status are registers loaded at completion, holding
//      the last result (0 after reset)
//   O0 output_mode = 0: z/status valid only while complete = 1 after an
//      operation
//   R  rst_mode 0 asynchronous, 1 synchronous, rst_n active low; complete = 1
//      after reset (H4); z/status = 0 after reset only with output_mode = 1
//      (O1): with output_mode = 0 no reset value is given (O0)
//   F  z and status equal DW_fp_div's for the same a, b, rnd
//   internal_reg, ieee_compliance: no effect on latency (header)
// The input_mode = 0 stability rule is not assumed: a ghost flag records
// whether a, b, rnd stayed equal to the start-cycle values, and the result is
// only checked while they did (exactly where the contract makes it defined).
// The reference DW_fp_div is loaded by flow/formal.py from the unmodified
// library sources (renamed ref_DW_fp_div), so planted bugs never reach it.

module DW_fp_div_seq_props #(parameter sig_width = 23, parameter exp_width = 8,
                             parameter ieee_compliance = 0, parameter num_cyc = 4,
                             parameter rst_mode = 0, parameter input_mode = 1,
                             parameter output_mode = 1, parameter early_start = 0,
                             parameter internal_reg = 1) (
  input [sig_width+exp_width:0] a,
  input [sig_width+exp_width:0] b,
  input [2:0]                   rnd,
  input                         clk, rst_n, start,
  input [sig_width+exp_width:0] z,
  input [7:0]                   status,
  input                         complete
);
  localparam integer N = sig_width + exp_width + 1;
  localparam integer L = num_cyc - 1 - early_start;       // H3: steps per operation

  reg         init = 1'b1;
  reg         busy = 1'b0;          // H4: an operation is in progress
  reg  [7:0]  rem  = 0;             // H3: steps still to go
  reg  [N-1:0] ca = 0, cb = 0;      // I: operands of the operation
  reg  [2:0]  cr  = 0;
  reg         stab = 1'b1;          // I: operands stayed stable (input_mode 0)
  reg         done = 1'b0;          // O0: an operation completed, no start since
  reg  [N-1:0] ra = 0, rb = 0;      // O1: operands of the result in the register
  reg  [2:0]  rr  = 0;
  reg         rgz  = 1'b1;          // O1: the register holds its reset value 0
  reg         rgk  = 1'b1;          // O1: its value is defined
  reg         ld   = 1'b0;          // O1: completion at the last edge

  wire same = (input_mode != 0) || (a == ca && b == cb && rnd == cr);  // I
  wire arst = (rst_mode == 0) && !rst_n;                  // R: asynchronous reset now
  wire fin  = busy && !start && rem == 1;                 // H3: completes at this edge

  // F: the reference value, for the operands of the result being checked
  wire [N-1:0] fz; wire [7:0] fs;
  DW_fp_div #(.sig_width(sig_width), .exp_width(exp_width), .ieee_compliance(ieee_compliance))
    ref_div (.a(output_mode != 0 ? ra : ca), .b(output_mode != 0 ? rb : cb),
             .rnd(output_mode != 0 ? rr : cr), .z(fz), .status(fs));

  always @(posedge clk) begin
    init <= 1'b0;
    ld   <= 1'b0;
    if (!rst_n) begin                                     // R (both modes reset at the edge)
      busy <= 1'b0; rem <= 0; done <= 1'b0; rgz <= 1'b1; rgk <= 1'b1;
    end else if (start) begin                             // H1
      busy <= 1'b1; rem <= L; ca <= a; cb <= b; cr <= rnd; stab <= 1'b1;
      done <= 1'b0;
    end else begin
      if ((busy || done) && !same) stab <= 1'b0;          // I
      if (busy) begin                                     // H3
        rem <= rem - 1'b1;
        if (rem == 1) begin
          busy <= 1'b0; done <= 1'b1; ld <= 1'b1;
          ra <= ca; rb <= cb; rr <= cr; rgz <= 1'b0; rgk <= stab && same;  // O1
        end
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                             // start from reset
    if (!init) begin
      if (arst) begin                                     // R: asynchronous, visible at once
        assert(complete);
        if (output_mode != 0) assert(z == 0 && status == 0);  // O1
      end else begin
        assert(complete == !busy);                        // H1, H3, H4
        if (output_mode != 0) begin
          if (rgz) assert(z == 0 && status == 0);         // O1: 0 after reset
          else if (rgk) assert(z == fz && status == fs);  // O1, F
          if (!ld && $past(rst_n) && !$past(arst))
            assert(z == $past(z) && status == $past(status));  // O1: holds between completions
        end else begin
          if (done && stab && same) assert(z == fz && status == fs);  // O0, F
        end
      end
    end
    // reachability (non-vacuity)
    cover(rst_n && fin);
    cover(rst_n && start && busy && rem == 1);                     // abort at the last step
    cover(rst_n && done && complete && stab && same && fs[0] == 0 && fs[5]); // inexact result read
    cover(rst_n && done && complete && stab && same && fs[7]);     // divide by zero read
    cover(rst_n && done && complete && stab && same && cr != 0 && fs[5]); // directed rounding
    cover(rst_n && busy && (output_mode == 0 || (rgk && !rgz && z != 0))); // last result held while busy
    cover(rst_n && done && $past(done) && $past(rst_n) && !$past(start)); // result stays readable
  end
endmodule
