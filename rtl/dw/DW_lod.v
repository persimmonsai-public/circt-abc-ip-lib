// DW_lod -- leading-one detector.
//   enc = number of leading ones of a (counting from the MSB);
//   dec = one-hot marker of the most significant 0 (all zero if a is all
//   ones). a all ones gives enc = all ones (library-defined, the same
//   choice as DW_lzd for a == 0).
// Architecture: DW_lzd of ~a.
module DW_lod #(parameter a_width = 8) (
  input  [a_width-1:0]       a,
  output [a_width-1:0]       dec,
  output [$clog2(a_width):0] enc
);
  DW_lzd #(a_width) u_lzd (.a(~a), .dec(dec), .enc(enc));
endmodule
