// CW_ashiftr -- arithmetic shift right (ChipWare interface; no DesignWare
// counterpart). Z = A >>> SH: A's MSB is copied into every vacated
// position; shifts of wA or more give all copies of the MSB.
module CW_ashiftr #(parameter wA = 2, parameter wSH = 1) (
  input  [wA-1:0]  A,
  input  [wSH-1:0] SH,
  output [wA-1:0]  Z
);
  wire [2*wA-1:0] ext = {{wA{A[wA-1]}}, A};
  wire [2*wA-1:0] sh  = ext >> SH;
  assign Z = (SH >= wA) ? {wA{A[wA-1]}} : sh[wA-1:0];
endmodule
