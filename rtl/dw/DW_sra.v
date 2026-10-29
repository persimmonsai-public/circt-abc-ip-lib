// DW_sra -- arithmetic shifter, preferred direction right.
//   SH_TC = 0: SH is unsigned, B = A >>> SH (A read as two's complement,
//     filled with its sign bit; library-defined, the part has no DATA_TC).
//   SH_TC = 1: SH is two's complement; SH < 0 shifts left by -SH (zero
//     fill).
//   Shifts of A_width or more leave only fill.
module DW_sra #(parameter A_width = 8, parameter SH_width = 3) (
  input  [A_width-1:0]  A,
  input  [SH_width-1:0] SH,
  input                 SH_TC,
  output [A_width-1:0]  B
);
  wire              neg = SH_TC & SH[SH_width-1];
  wire [SH_width:0] mag = neg ? ({1'b0, ~SH} + 1'b1) : {1'b0, SH};
  wire [2*A_width-1:0] ext = {{A_width{A[A_width-1]}}, A};
  wire [2*A_width-1:0] rsh = ext >> mag;
  // a right shift of A_width or more leaves only sign bits
  wire [A_width-1:0]   rs  = (mag >= A_width) ? {A_width{A[A_width-1]}} : rsh[A_width-1:0];
  assign B = neg ? (A << mag) : rs;
endmodule
