// DW_rash -- arithmetic shifter, right-shift oriented (mirror of DW01_ash).
//   SH_TC = 0: B = A >> SH, filling with A's sign when DATA_TC = 1.
//   SH_TC = 1: SH is two's complement; SH < 0 shifts left by -SH (zero fill).
module DW_rash #(parameter A_width = 8, parameter SH_width = 3) (
  input  [A_width-1:0]  A,
  input                 DATA_TC,
  input  [SH_width-1:0] SH,
  input                 SH_TC,
  output [A_width-1:0]  B
);
  wire              neg = SH_TC & SH[SH_width-1];
  wire [SH_width:0] mag = neg ? ({1'b0, ~SH} + 1'b1) : {1'b0, SH};
  wire [A_width-1:0] fill = {A_width{DATA_TC & A[A_width-1]}};
  wire [2*A_width-1:0] rsh = {fill, A} >> mag;
  // A shift of A_width or more leaves only fill (the 2*A_width-bit
  // intermediate alone would run out of fill bits at 2*A_width).
  wire [A_width-1:0] rb = (mag >= A_width) ? fill : rsh[A_width-1:0];
  assign B = neg ? (A << mag) : rb;
endmodule
