// DW_fp_flt2i -- IEEE 754 floating point to two's complement integer
// conversion: z = a rounded to an integer by rnd.
// Interface: Synopsys public template DW_fp_flt2i_inst.v (parameters
// sig_width, exp_width, isize, ieee_compliance; ports a, rnd, z, status).
// Library-defined (see doc/families/fp.md): rnd encoding; status bit 0 =
// z is 0, bit 2 invalid, bit 5 inexact, bit 6 huge_int; out of range
// (including +-inf) saturates to the most positive / most negative
// integer with invalid and huge_int set; NaN gives the most positive
// integer with invalid set. ieee_compliance = 0 behaves like 1.
module DW_fp_flt2i #(parameter sig_width = 23, parameter exp_width = 8,
                     parameter isize = 32, parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [isize-1:0]             z,
  output [7:0]                   status
);
  localparam integer P  = sig_width + 1;
  localparam integer WW = isize + P + 1;          // integer bits . P+1 fraction bits
  localparam integer EW = exp_width + $clog2(isize + 3 * sig_width + 10) + 3;
  localparam integer SW = $clog2(WW + 1) + 1;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire s, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [P-1:0] ma;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(s), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));

  // |a| = ma * 2^(k - sig_width), k = unbiased exponent
  wire [EW-1:0] k = {{(EW-exp_width){1'b0}}, ea} - BIAS;
  wire tiny_a = $signed(k) < -1;                          // |a| < 1/2
  wire huge_a   = $signed(k) >= isize;                      // |a| >= 2^isize
  wire [EW-1:0] sh0 = k + 2;
  wire [SW-1:0] sh  = (tiny_a | huge_a) ? {SW{1'b0}} : sh0[SW-1:0];
  wire [WW-1:0] X = {{(WW-P){1'b0}}, ma} << sh;
  wire [isize-1:0] ip = tiny_a ? {isize{1'b0}} : X[WW-1:P+1];
  wire g  = ~tiny_a & X[P];
  wire sk = tiny_a ? (|ma) : (|X[P-1:0]);

  wire rne = (rnd == 3'd0) | (rnd == 3'd6) | (rnd == 3'd7);
  wire inc = rne ? (g & (sk | ip[0]))
           : (rnd == 3'd1) ? 1'b0
           : (rnd == 3'd2) ? (~s & (g | sk))
           : (rnd == 3'd3) ? (s & (g | sk))
           : (rnd == 3'd4) ? g
           : (g | sk);
  // mag = ip + inc is not formed: the range check and the zero test use ip and
  // inc directly, and the signed result is one increment,
  // -(ip + inc) = ~ip + ~inc, i.e. zi = (ip ^ s) + (inc ^ s)
  wire [isize-1:0] lim1 = {1'b0, {(isize-1){1'b1}}};     // 2^(isize-1) - 1
  wire top  = ip[isize-1];                               // ip >= 2^(isize-1)
  wire at1  = (ip == lim1);                              // ip == 2^(isize-1) - 1
  wire atl  = top & ~|ip[isize-2:0];                     // ip == 2^(isize-1)
  // s: ip + inc > 2^(isize-1); else ip + inc >= 2^(isize-1)
  wire ovf = ia | huge_a | (s ? ((top & ~atl) | (atl & inc)) : (top | (at1 & inc)));
  wire [isize-1:0] imax = {1'b0, {(isize-1){1'b1}}};
  wire [isize-1:0] imin = {1'b1, {(isize-1){1'b0}}};
  wire [isize-1:0] zi = (ip ^ {isize{s}}) + {{(isize-1){1'b0}}, inc ^ s};
  assign z = na ? imax : ovf ? (s ? imin : imax) : zi;
  wire ok = ~na & ~ovf;
  assign status = {1'b0, ~na & ovf, ok & (g | sk), 2'b00, na | ovf, 1'b0, ok & ~|ip & ~inc};
endmodule
