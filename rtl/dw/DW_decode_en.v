// DW_decode_en -- binary decoder with enable.
//   b = one-hot of a (b[a] = 1) when en = 1; b = 0 when en = 0.
module DW_decode_en #(parameter width = 3) (
  input                  en,
  input  [width-1:0]     a,
  output [(1<<width)-1:0] b
);
  assign b = {{((1 << width) - 1){1'b0}}, en} << a;
endmodule
