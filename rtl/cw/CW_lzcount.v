// CW_lzcount -- leading-zero counter (ChipWare interface; no DesignWare
// counterpart with these ports).
//   Z = number of leading zeros of A, truncated to wZ bits; A == 0 counts
//   wA (library-defined). All0 = (A == 0).
module CW_lzcount #(parameter wA = 2, parameter wZ = 1) (
  input  [wA-1:0] A,
  output [wZ-1:0] Z,
  output          All0
);
  localparam integer CW = $clog2(wA + 1);
  localparam integer XW = (CW > wZ) ? CW : wZ;
  reg [XW-1:0] c;
  integer i;
  always @* begin
    c = wA;
    for (i = 0; i < wA; i = i + 1)       // the highest set bit wins
      if (A[i]) c = wA - 1 - i;
  end
  assign Z    = c[wZ-1:0];
  assign All0 = ~|A;
endmodule
