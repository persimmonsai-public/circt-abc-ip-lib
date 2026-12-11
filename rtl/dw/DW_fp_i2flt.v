// DW_fp_i2flt -- integer to IEEE 754 floating point conversion:
// z = a rounded by rnd. isign = 1: a is two's complement; 0: unsigned.
// Interface: Synopsys public template DW_fp_i2flt_inst.v (parameters
// sig_width, exp_width, isize, isign; ports a, rnd, z, status).
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout (huge when the integer exceeds the format's range); 0 converts
// to +0.
module DW_fp_i2flt #(parameter sig_width = 23, parameter exp_width = 8,
                     parameter isize = 32, parameter isign = 1) (
  input  [isize-1:0]             a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer P  = sig_width + 1;
  localparam integer MW = isize + P + 2;
  localparam integer CW = $clog2(isize + 1);
  localparam integer EW = exp_width + $clog2(isize + 3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  // every nonzero integer of isize bits is a normal number of the format and
  // cannot overflow when isize + 2 <= bias (e.g. 32 or 64 bits to fp32): the
  // rounder needs no subnormal or overflow logic
  localparam integer NOEXC = (isize + 2 <= (1 << (exp_width - 1)) - 1) ? 1 : 0;

  wire neg = (isign != 0) & a[isize-1];
  wire [isize-1:0] mag = neg ? (~a + 1'b1) : a;
  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(isize), .CW(CW)) u_lz (.a(mag), .cnt(lz));
  wire [isize-1:0] mn = mag << lz;
  wire [EW-1:0] E = BIAS + (isize - 1) - {{(EW-CW){1'b0}}, lz};
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(MW), .EW(EW), .NOEXC(NOEXC)) u_rnd (
    .s(neg), .E(E), .M({mn, {(P+2){1'b0}}}), .st(1'b0), .rnd(rnd),
    .z(z), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));
  assign status = {2'b00, ix, hg, tn, 1'b0, nf, zf};
endmodule
