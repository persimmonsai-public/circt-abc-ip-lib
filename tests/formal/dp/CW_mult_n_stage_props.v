// Port-level properties of CW_mult_n_stage (flow/formal.py), from the
// contract in rtl/cw/CW_mult_n_stage.v's header, doc/families/dp.md
// (library-defined row "DW02_mult_n_stage, CW_mult_n_stage" latency) and
// doc/ip/CW_mult_n_stage.md, not from the implementation: the only state
// here is ghost state rebuilt from the ports.
//   C1 Z = A * B, two's complement when TC = 1 (wA + wB bits, exact)
//   C2 latency: stages - 1 registers on the rising edge of CLK: the product
//      of the operands applied before edge t appears after edge
//      t + stages - 2, exactly (one arbitrary operand set is tracked)
//   C3 stages = 1 is combinational; no reset, no enable: the pipeline
//      advances at every edge
module CW_mult_n_stage_props #(parameter wA = 8, parameter wB = 8, parameter stages = 2) (
  input [wA-1:0] A, input [wB-1:0] B, input TC, CLK,
  input [wA+wB-1:0] Z
);
  localparam integer P  = wA + wB;
  localparam integer D  = stages - 1;                     // registers (C2)
  localparam integer CW = $clog2(stages + 1);

  // C1: the reference product of the current operands
  wire signed [P-1:0] p_s = $signed(A) * $signed(B);
  wire        [P-1:0] p_u = A * B;
  wire        [P-1:0] ref = TC ? p_s : p_u;

  reg          trk = 1'b0;                                // tracking an operand set (C2)
  reg [CW-1:0] pos = 0;                                   // edges still to go
  reg [P-1:0]  tw  = 0;                                   // its product
  (* anyseq *) wire pick;

  always @(posedge CLK) begin                             // C3: every edge advances
    if (trk) begin
      if (pos == 0) trk <= 1'b0; else pos <= pos - 1'b1;
    end
    if (pick && (!trk || pos == 0)) begin
      trk <= 1'b1; pos <= D - 1; tw <= ref;
    end
  end

  always @(posedge CLK) begin
    if (D == 0) assert(Z == ref);                         // C1, C3 combinational
    else if (trk && pos == 0) assert(Z == tw);            // C1, C2
    // reachability (non-vacuity)
    if (D == 0) begin
      cover(TC && Z[P-1]);
      cover(!TC && Z[P-1]);
    end else begin
      cover(trk && pos == 0 && TC && Z[P-1]);
      cover(trk && pos == 0 && !TC && Z[P-1]);
    end
  end
endmodule
