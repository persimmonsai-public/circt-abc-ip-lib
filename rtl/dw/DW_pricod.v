// DW_pricod -- priority coder.
//   cod = one-hot marker of the most significant 1 of a (0 when a == 0);
//   zero = (a == 0).
module DW_pricod #(parameter a_width = 8) (
  input  [a_width-1:0] a,
  output [a_width-1:0] cod,
  output               zero
);
  // h[i] = some bit above i is set
  wire [a_width:0] h;
  assign h[a_width] = 1'b0;
  genvar i;
  generate
    for (i = 0; i < a_width; i = i + 1) begin : g_bit
      assign cod[i] = a[i] & ~h[i+1];
      assign h[i]   = h[i+1] | a[i];
    end
  endgenerate
  assign zero = ~h[0];
endmodule
