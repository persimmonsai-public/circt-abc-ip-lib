// cip_fp_rnd -- round an exact (or sticky-extended) result into the IEEE
// format (internal helper of the DW_fp_* family).
//
// Input value: (-1)^s * 2^(E - bias) * M / 2^(MW-1), plus "a little more"
// when st = 1 (bits below M's LSB were nonzero). M must be normalized
// (M[MW-1] = 1) or zero; E is signed (EW bits) and may lie outside the
// format's range. MW >= sig_width + 2.
//
// rnd: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf,
//      4 nearest with ties away from zero, 5 away from zero; 6 and 7 are
//      reserved and behave like 0. The whole encoding is library-defined
//      (doc/families/fp.md) and may differ from the vendor components.
// Flags: huge = overflow (rounded with unbounded exponent above MaxNorm);
//        tiny = nonzero result whose rounding with an unbounded exponent
//        is below MinNorm (IEEE "after rounding" tininess), exact or not;
//        inexact = z differs from the exact value; zero / inf describe z.
// Overflow gives inf or MaxNorm by mode; results below MinNorm are
// rounded as subnormals (gradual underflow).
// The logic is cip_fp_rnd_pre (shift, sticky, decision) and cip_fp_rnd_post
// (increment, overflow, result) wired together.
module cip_fp_rnd #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter MW = 27, parameter EW = 12) (
  input                          s,
  input  [EW-1:0]                E,
  input  [MW-1:0]                M,
  input                          st,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output                         huge,
  output                         tiny,
  output                         inexact,
  output                         zero,
  output                         inf
);
  wire mz, den, inc, lost, tz;
  wire [EW-1:0]      ef;
  wire [sig_width:0] kept;
  cip_fp_rnd_pre #(.sig_width(sig_width), .exp_width(exp_width), .MW(MW), .EW(EW)) u_pre (
    .s(s), .E(E), .M(M), .st(st), .rnd(rnd), .mz(mz), .den(den), .ef(ef), .kept(kept), .inc(inc), .lost(lost), .tz(tz));
  cip_fp_rnd_post #(.sig_width(sig_width), .exp_width(exp_width), .EW(EW)) u_post (
    .s(s), .rnd(rnd), .mz(mz), .den(den), .ef(ef), .kept(kept), .inc(inc), .lost(lost), .tz(tz),
    .z(z), .huge(huge), .tiny(tiny), .inexact(inexact), .zero(zero), .inf(inf));
endmodule
