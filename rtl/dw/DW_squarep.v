// DW_squarep -- partial-product squarer.
//   out0 + out1 == a * a mod 2^(2*width) (two's complement when tc = 1).
//   The split between out0 and out1 is implementation defined (here the
//   carry-save reduction of DW02_multp with both operands = a); only the
//   sum is specified and checked. verif_en is accepted and ignored.
module DW_squarep #(parameter width = 8, parameter verif_en = 2) (
  input  [width-1:0]   a,
  input                tc,
  output [2*width-1:0] out0,
  output [2*width-1:0] out1
);
  DW02_multp #(width, width, 2 * width) u_multp (
    .a(a), .b(a), .tc(tc), .out0(out0), .out1(out1));
endmodule
