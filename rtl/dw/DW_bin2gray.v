// DW_bin2gray -- binary to Gray code.  g = b ^ (b >> 1)
module DW_bin2gray #(parameter width = 8) (
  input  [width-1:0] b,
  output [width-1:0] g
);
  assign g = b ^ (b >> 1);
endmodule
