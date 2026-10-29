// DW_gray2bin -- Gray code to binary.  b[i] = ^g[width-1:i]
module DW_gray2bin #(parameter width = 8) (
  input  [width-1:0] g,
  output [width-1:0] b
);
  genvar i;
  generate
    for (i = 0; i < width; i = i + 1) begin : g_bit
      assign b[i] = ^(g >> i);
    end
  endgenerate
endmodule
