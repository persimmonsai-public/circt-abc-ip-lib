// DW_lsd -- leading-signs detector.
//   enc = number of sign bits that precede the least significant sign bit,
//   i.e. (length of the run of bits equal to a's MSB) - 1: the left shift
//   that normalizes a as a two's complement number. All bits equal gives
//   a_width - 1.
//   dec = one-hot marker of the least significant sign bit, bit
//   a_width-1-enc (library-defined: the public material says only
//   "decoded value").
module DW_lsd #(parameter a_width = 8) (
  input  [a_width-1:0] a,
  output [((a_width > 1) ? $clog2(a_width) : 1)-1:0] enc,
  output [a_width-1:0] dec
);
  localparam integer EW = (a_width > 1) ? $clog2(a_width) : 1;
  reg [EW-1:0]      e;
  reg [a_width-1:0] d;
  integer i;
  always @* begin
    e = a_width - 1;
    d = {{(a_width-1){1'b0}}, 1'b1};
    // the highest i with a[i] != a[i+1] wins (ascending loop)
    for (i = 0; i < a_width - 1; i = i + 1)
      if (a[i] ^ a[i+1]) begin
        e = a_width - 2 - i;
        d = {{(a_width-1){1'b0}}, 1'b1} << (i + 1);
      end
  end
  assign enc = e;
  assign dec = d;
endmodule
