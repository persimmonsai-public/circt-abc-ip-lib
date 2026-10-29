// Port-level properties of DW_div_pipe (flow/formal.py), from the
// contract in rtl/dw/DW_div_pipe.v's header (DW_div semantics as documented
// in rtl/dw/DW_div.v's header), doc/families/dp.md (library-defined rows
// "_pipe" latency/stall, rst_mode, op_iso_mode) and doc/ip/DW_div_pipe.md,
// not from the implementation: the only state here is ghost state rebuilt
// from the ports.
//   C1 quotient = a / b: unsigned (tc_mode 0) or two's complement rounding
//      toward 0 (tc_mode 1; -2^(a_width-1) / -1 wraps), a_width bits
//   C2 rem_mode 1: remainder = a - quotient*b, sign of a (Verilog %);
//      rem_mode 0: modulus, sign of b (floor sense: the remainder plus b
//      when it is non-zero and the signs differ)
//   C3 divide_by_0 = (b == 0); then quotient = all ones (tc_mode 0) or the
//      saturated value of a's sign (tc_mode 1), remainder = a's low bits
//   C4 latency: the result for the operands applied at an advancing edge is
//      at the outputs after num_stages - 1 advancing edges, exactly
//   C5 stall_mode = 0: advance every cycle; 1: all stages advance when
//      en = 1 and hold when en = 0
//   C6 rst_mode 0: no reset; 1: asynchronous (outputs 0 while rst_n is
//      low); 2: synchronous; reset clears the whole output pipeline to 0
//   C7 num_stages = 1 is combinational; op_iso_mode is ignored
module DW_div_pipe_props #(parameter a_width = 8, parameter b_width = 8,
                           parameter tc_mode = 0, parameter rem_mode = 1,
                           parameter num_stages = 2, parameter stall_mode = 1,
                           parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en,
  input [a_width-1:0] a, input [b_width-1:0] b,
  input [a_width-1:0] quotient, input [b_width-1:0] remainder, input divide_by_0
);
  localparam integer OW = a_width + b_width + 1;
  localparam integer W  = (a_width > b_width ? a_width : b_width) + 1;
  localparam integer D  = num_stages - 1;
  localparam integer CW = $clog2(num_stages + 1);

  // C1-C3: the reference result of the current operands
  wire signed [W-1:0] sa = (tc_mode != 0) ? $signed(a) : $signed({1'b0, a});
  wire signed [W-1:0] sb = (tc_mode != 0) ? $signed(b) : $signed({1'b0, b});
  wire signed [W-1:0] sq = sa / sb;                       // toward zero
  wire signed [W-1:0] sr = sa % sb;                       // sign of a
  wire signed [W-1:0] sm = (sr != 0 && (sa < 0) != (sb < 0)) ? sr + sb : sr;   // sign of b
  wire                z  = (b == 0);
  wire [a_width-1:0] q_dz = (tc_mode == 0) ? {a_width{1'b1}}
                          : (a[a_width-1] ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}});
  wire [a_width-1:0] q_r = z ? q_dz : sq[a_width-1:0];
  wire [b_width-1:0] r_r = z ? sa[b_width-1:0] : ((rem_mode != 0) ? sr[b_width-1:0] : sm[b_width-1:0]);
  wire [OW-1:0]      ref = {q_r, r_r, z};
  wire [OW-1:0]      out = {quotient, remainder, divide_by_0};

  reg          init = 1'b1;
  wire adv    = (stall_mode == 0) || en;                  // C5
  wire rstc   = (rst_mode != 0) && !rst_n;                // C6: reset at this edge
  wire areset = (rst_mode == 1) && !rst_n;                // C6: asynchronous, active now

  reg          trk = 1'b0;                                // tracking an operand set (C4)
  reg [CW-1:0] pos = 0;                                   // advancing edges still to go
  reg [OW-1:0] tw  = 0;                                   // its result
  reg          clr = 1'b0;                                // a reset has happened (C6)
  reg [CW-1:0] fill = 0;                                  // advancing edges since then
  (* anyseq *) wire pick;

  always @(posedge clk) begin
    init <= 1'b0;
    if (rstc) begin
      trk <= 1'b0; clr <= 1'b1; fill <= 0;
    end else if (adv) begin
      if (fill < D) fill <= fill + 1'b1;
      if (trk) begin
        if (pos == 0) trk <= 1'b0; else pos <= pos - 1'b1;
      end
      if (pick && (!trk || pos == 0)) begin
        trk <= 1'b1; pos <= D - 1; tw <= ref;
      end
    end
  end

  always @(posedge clk) begin
    if (D == 0) begin
      assert(out == ref);                                           // C1-C3, C7
    end else begin
      if (areset) assert(out == 0);                                 // C6 asynchronous
      if (!areset) begin
        if (trk && pos == 0) assert(out == tw);                     // C1-C4
        if (clr && fill < D) assert(out == 0);                      // C6 clears every stage
        if (!init && stall_mode != 0 && !$past(en) && !$past(rstc))
          assert(out == $past(out));                                // C5 hold
      end
    end
    // reachability (non-vacuity)
    if (D > 0) begin
      cover(!areset && trk && pos == 0 && divide_by_0);
      cover(!areset && trk && pos == 0 && remainder != 0 && (tc_mode == 0 || quotient[a_width-1]));
      if (stall_mode != 0)
        cover(!areset && trk && pos == 0 && !$past(adv) && $past(trk)); // arrives after a stall
      if (rst_mode != 0)
        cover(clr && rst_n && fill == D && $past(fill) == D - 1 && $past(rst_n)); // last cleared stage leaves
      cover(rst_n && !$past(rst_n) && $past(out) != 0);                   // reset of a non-zero output
    end else begin
      cover(divide_by_0);
      cover(remainder != 0 && (tc_mode == 0 || quotient[a_width-1]));
    end
  end
endmodule
