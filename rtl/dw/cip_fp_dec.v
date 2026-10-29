// cip_fp_dec -- IEEE 754 field decode (internal helper of the DW_fp_* family).
//   e = biased exponent with subnormals mapped to 1 (their true scale),
//   m = significand with the hidden bit, so |a| = m * 2^(e - bias - sig_width)
//   for every finite a. snan = NaN with the fraction MSB clear.
module cip_fp_dec #(parameter sig_width = 23, parameter exp_width = 8) (
  input  [sig_width+exp_width:0] a,
  output                         s,
  output [exp_width-1:0]         e,
  output [sig_width:0]           m,
  output                         zero,
  output                         inf,
  output                         nan,
  output                         snan
);
  wire [exp_width-1:0] ef = a[sig_width+exp_width-1:sig_width];
  wire [sig_width-1:0] f  = a[sig_width-1:0];
  wire ez = ~|ef;
  wire eo = &ef;
  assign s    = a[sig_width+exp_width];
  assign e    = ez ? {{(exp_width-1){1'b0}}, 1'b1} : ef;
  assign m    = {~ez, f};
  assign zero = ez & ~|f;
  assign inf  = eo & ~|f;
  assign nan  = eo & |f;
  assign snan = nan & ~f[sig_width-1];
endmodule
