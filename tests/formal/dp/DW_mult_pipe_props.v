// Port-level properties of DW_mult_pipe (flow/formal.py), from the
// contract in rtl/dw/DW_mult_pipe.v's header, doc/families/dp.md
// (library-defined rows "_pipe" latency/stall, rst_mode, op_iso_mode) and
// doc/ip/DW_mult_pipe.md, not from the implementation: the only state here
// is ghost state rebuilt from the ports.
//   C1 product = a * b, two's complement when tc = 1 (a_width + b_width
//      bits, exact)
//   C2 latency: the product of the operands applied at an edge where the
//      pipeline advances is at the output after num_stages - 1 advancing
//      edges, exactly (one arbitrary operand set is tracked)
//   C3 stall_mode = 0: the pipeline advances every cycle (en ignored);
//      1: all stages advance when en = 1 and hold when en = 0
//   C4 rst_mode 0: no reset (rst_n ignored); 1: asynchronous (product = 0
//      while rst_n is low); 2: synchronous; reset clears the whole output
//      pipeline to 0
//   C5 num_stages = 1 is combinational
//   C6 op_iso_mode is ignored (the same properties at op_iso_mode 0 and 1)
module DW_mult_pipe_props #(parameter a_width = 2, parameter b_width = 2,
                            parameter num_stages = 2, parameter stall_mode = 1,
                            parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc,
  input [a_width-1:0] a, input [b_width-1:0] b,
  input [a_width+b_width-1:0] product
);
  localparam integer P  = a_width + b_width;
  localparam integer D  = num_stages - 1;                 // registers (C2)
  localparam integer CW = $clog2(num_stages + 1);

  // C1: the reference product of the current operands
  wire signed [P-1:0] p_s = $signed(a) * $signed(b);
  wire        [P-1:0] p_u = a * b;
  wire        [P-1:0] ref = tc ? p_s : p_u;

  reg          init = 1'b1;
  wire adv    = (stall_mode == 0) || en;                  // C3: stages move at this edge
  wire rstc   = (rst_mode != 0) && !rst_n;                // C4: reset at this edge
  wire areset = (rst_mode == 1) && !rst_n;                // C4: asynchronous, active now

  reg          trk = 1'b0;                                // tracking an operand set (C2)
  reg [CW-1:0] pos = 0;                                   // advancing edges still to go
  reg [P-1:0]  tw  = 0;                                   // its product
  reg          clr = 1'b0;                                // a reset has happened (C4)
  reg [CW-1:0] fill = 0;                                  // advancing edges since then
  (* anyseq *) wire pick;                                 // which operand set is tracked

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
      assert(product == ref);                                       // C1, C5
    end else begin
      if (areset) assert(product == 0);                             // C4 asynchronous
      if (!areset) begin
        if (trk && pos == 0) assert(product == tw);                 // C1, C2
        if (clr && fill < D) assert(product == 0);                  // C4 clears every stage
        if (!init && stall_mode != 0 && !$past(en) && !$past(rstc))
          assert(product == $past(product));                        // C3 hold
      end
    end
    // reachability (non-vacuity)
    if (D > 0) begin
      cover(!areset && trk && pos == 0 && product != 0 && tc && product[P-1]);
      if (stall_mode != 0)
        cover(!areset && trk && pos == 0 && !$past(adv) && $past(trk)); // arrives after a stall
      if (rst_mode != 0)
        cover(clr && rst_n && fill == D && $past(fill) == D - 1 && $past(rst_n)); // last cleared stage leaves
      cover(rst_n && !$past(rst_n) && $past(product) != 0);               // reset of a non-zero output
    end else begin
      cover(product != 0 && tc && product[P-1]);
    end
  end
endmodule
