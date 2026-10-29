// Port-level properties of DW02_mult_3_stage (flow/formal.py), from the contract
// in rtl/dw/DW02_mult_3_stage.v's header, doc/families/dp.md (library-defined row
// "DW02_mult_n_stage, CW_mult_n_stage" latency) and doc/ip/DW02_mult_3_stage.md, not
// from the implementation: the only state here is ghost state rebuilt from
// the ports.
//   C1 PRODUCT = A * B, two's complement when TC = 1 (A_width + B_width
//      bits, exact)
//   C2 latency: 3 - 1 = 2 registers on the rising edge of CLK: the product of
//      the operands applied before edge t appears after edge t + 3 - 2, exactly
//      (one arbitrary operand set is tracked)
//   C3 no reset, no enable: the pipeline advances at every edge
module DW02_mult_3_stage_props #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  input [A_width+B_width-1:0] PRODUCT
);
  localparam integer P  = A_width + B_width;
  localparam integer D  = 2;                                 // registers (C2)
  localparam integer CW = $clog2(D + 1);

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
    if (trk && pos == 0) assert(PRODUCT == tw);           // C1, C2
    // reachability (non-vacuity)
    cover(trk && pos == 0 && TC && PRODUCT[P-1]);
    cover(trk && pos == 0 && !TC && PRODUCT[P-1]);
  end
endmodule
