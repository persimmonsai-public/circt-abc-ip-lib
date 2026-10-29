// Formal harness: DW02_mult_6_stage with its port-level properties.
module DW02_mult_6_stage_fv #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK);
  wire [A_width+B_width-1:0] PRODUCT;
  DW02_mult_6_stage #(A_width, B_width) dut (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
  DW02_mult_6_stage_props #(A_width, B_width) props (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule
