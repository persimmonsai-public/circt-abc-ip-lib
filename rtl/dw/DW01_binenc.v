// DW01_binenc -- binary encoder.
//   ADDR = bit position of the least significant 1 of A (the definition
//   ChipWare's public table gives for CW_binenc), truncated to
//   ADDR_width. A == 0 gives ADDR = all ones (library-defined).
module DW01_binenc #(parameter A_width = 8, parameter ADDR_width = 4) (
  input  [A_width-1:0]    A,
  output [ADDR_width-1:0] ADDR
);
  reg [ADDR_width-1:0] e;
  integer i;
  always @* begin
    e = {ADDR_width{1'b1}};
    for (i = A_width - 1; i >= 0; i = i - 1)   // the lowest set bit wins
      if (A[i]) e = i;
  end
  assign ADDR = e;
endmodule
