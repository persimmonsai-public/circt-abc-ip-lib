// DW_lzd -- leading-zero detector.
//   enc = number of leading zeros of a (counting from the MSB);
//   dec = one-hot marker of the most-significant 1 (all zero if a == 0).
//   a == 0 gives enc = all ones (not specified publicly).
module DW_lzd #(parameter a_width = 8) (
  input  [a_width-1:0]                a,
  output [a_width-1:0]                dec,
  output [$clog2(a_width):0]           enc
);
  localparam integer EW = $clog2(a_width) + 1;   // fits 0..a_width
  reg [EW-1:0]     e;
  reg [a_width-1:0] d;
  integer i;
  always @* begin
    e = {EW{1'b1}};
    d = {a_width{1'b0}};
    for (i = 0; i < a_width; i = i + 1)
      if (a[i]) begin
        e = a_width - 1 - i;
        d = {{(a_width-1){1'b0}}, 1'b1} << i;
      end
  end
  assign enc = e;
  assign dec = d;
endmodule
