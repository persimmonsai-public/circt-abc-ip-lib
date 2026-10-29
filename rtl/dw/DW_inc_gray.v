// DW_inc_gray -- Gray code incrementer.  z = gray(bin(a) + ci)
module DW_inc_gray #(parameter width = 8) (
  input  [width-1:0] a,
  input              ci,
  output [width-1:0] z
);
  wire [width-1:0] bin;
  genvar i;
  generate
    for (i = 0; i < width; i = i + 1) begin : g_bit
      assign bin[i] = ^(a >> i);
    end
  endgenerate
  wire [width-1:0] nxt = bin + {{(width-1){1'b0}}, ci};
  assign z = nxt ^ (nxt >> 1);
endmodule
