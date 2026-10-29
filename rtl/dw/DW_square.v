// DW_square -- squarer.  square = a * a; tc = 1 treats a as two's complement.
module DW_square #(parameter width = 8) (
  input  [width-1:0]   a,
  input                tc,
  output [2*width-1:0] square
);
  wire [2*width-1:0] ax = {{width{tc & a[width-1]}}, a};
  assign square = ax * ax;
endmodule
