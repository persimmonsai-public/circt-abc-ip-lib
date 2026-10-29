// cip_fp_norm -- normalize a decoded significand (internal helper of the
// DW_fp_* family): mn = m shifted left until its MSB is 1, en = e minus the
// shift, as a signed EW-bit exponent (so subnormal inputs get exponents
// below 1). m == 0 gives mn = 0.
module cip_fp_norm #(parameter sig_width = 23, parameter exp_width = 8,
                     parameter EW = 12) (
  input  [exp_width-1:0]  e,
  input  [sig_width:0]    m,
  output [sig_width:0]    mn,
  output [EW-1:0]         en
);
  localparam integer P  = sig_width + 1;
  localparam integer CW = $clog2(P + 1);
  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(P), .CW(CW)) u_lzc (.a(m), .cnt(lz));
  assign mn = m << lz;
  assign en = {{(EW-exp_width){1'b0}}, e} - {{(EW-CW){1'b0}}, lz};
endmodule
