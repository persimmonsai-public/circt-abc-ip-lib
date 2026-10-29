// CW_lshiftr -- logical shift right (ChipWare interface; no DesignWare
// counterpart). Z = A >> SH, zero fill; shifts of wA or more give 0.
module CW_lshiftr #(parameter wA = 2, parameter wSH = 1) (
  input  [wA-1:0]  A,
  input  [wSH-1:0] SH,
  output [wA-1:0]  Z
);
  assign Z = A >> SH;
endmodule
