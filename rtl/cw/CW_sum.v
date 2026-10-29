// CW_sum -- vector adder (ChipWare interface).
//   Z = sum of the nI words of A (word i is A[i*wAi +: wAi]), each zero-
//   (TC = 0) or sign- (TC = 1) extended to wZ bits, mod 2^wZ.
// Unlike DW02_sum, ChipWare's part has a TC input and an independent output
// width, so it is implemented here rather than wrapped.
module CW_sum #(parameter nI = 2, parameter wAi = 8, parameter wZ = 8) (
  input  [nI*wAi-1:0] A,
  input               TC,
  output [wZ-1:0]     Z
);
  localparam integer XW = (wZ > wAi) ? wZ : wAi;
  reg [XW-1:0] s;
  integer i;
  always @* begin
    s = {XW{1'b0}};
    for (i = 0; i < nI; i = i + 1)
      s = s + {{(XW-wAi+1){TC & A[i*wAi+wAi-1]}}, A[i*wAi +: wAi]};
  end
  assign Z = s[wZ-1:0];
endmodule
