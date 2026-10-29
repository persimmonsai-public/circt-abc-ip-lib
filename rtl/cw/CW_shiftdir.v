// CW_shiftdir -- three-function shifter (ChipWare interface; no
// DesignWare counterpart). From ChipWare's public table:
//   LEFT = 1: Z = A << SH (logical);  LEFT = 0, TC = 0: Z = A >> SH
//   (logical);  LEFT = 0, TC = 1: Z = A >>> SH (arithmetic).
module CW_shiftdir #(parameter wA = 2, parameter wSH = 1) (
  input  [wA-1:0]  A,
  input  [wSH-1:0] SH,
  input            LEFT,
  input            TC,
  output [wA-1:0]  Z
);
  wire [2*wA-1:0] ext = {{wA{TC & A[wA-1]}}, A};
  wire [2*wA-1:0] rsh = ext >> SH;
  wire [wA-1:0]   rs  = (SH >= wA) ? {wA{TC & A[wA-1]}} : rsh[wA-1:0];
  assign Z = LEFT ? (A << SH) : rs;
endmodule
