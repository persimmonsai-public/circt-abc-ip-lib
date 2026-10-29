// DW_lza -- leading-zero anticipator for a - b.
//   count = number of leading zeros of the width-bit difference |a - b|
//   (a and b unsigned), saturated at width - 1 (so a == b and a - b == 1
//   both give width - 1). A real anticipator may be one short; this one
//   is exact, which lies inside that tolerance. a < b is outside the
//   public definition; |a - b| is used (library-defined).
// Architecture: subtract, then a leading-zero count.
module DW_lza #(parameter width = 7) (
  input  [width-1:0]         a,
  input  [width-1:0]         b,
  output [$clog2(width)-1:0] count
);
  localparam integer CW = $clog2(width);
  wire [width:0]   d = {1'b0, a} - {1'b0, b};
  wire [width-1:0] m = d[width] ? (b - a) : d[width-1:0];
  reg  [CW-1:0]    c;
  integer i;
  always @* begin
    c = width - 1;
    for (i = 0; i < width; i = i + 1)
      if (m[i]) c = width - 1 - i;
  end
  assign count = c;
endmodule
