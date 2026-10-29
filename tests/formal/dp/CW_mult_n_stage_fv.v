// Formal harness: CW_mult_n_stage with its port-level properties.
module CW_mult_n_stage_fv #(parameter wA = 8, parameter wB = 8, parameter stages = 2) (
  input [wA-1:0] A, input [wB-1:0] B, input TC, CLK);
  wire [wA+wB-1:0] Z;
  CW_mult_n_stage #(wA, wB, stages) dut (.A(A), .B(B), .TC(TC), .CLK(CLK), .Z(Z));
  CW_mult_n_stage_props #(wA, wB, stages) props (.A(A), .B(B), .TC(TC), .CLK(CLK), .Z(Z));
endmodule
