// CW_binenc -- binary encoder (ChipWare interface).
//   Z = position of the least significant 1 of A (DW01_binenc), ERR =
//   (A == 0). ChipWare's part has the ERR output that DW01_binenc lacks,
//   so it is implemented here rather than generated as a wrapper.
module CW_binenc #(parameter wA = 2, parameter wZ = 1) (
  input  [wA-1:0] A,
  output [wZ-1:0] Z,
  output          ERR
);
  DW01_binenc #(wA, wZ) u_binenc (.A(A), .ADDR(Z));
  assign ERR = ~|A;
endmodule
