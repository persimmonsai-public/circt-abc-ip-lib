// DW_fp_sqrt -- IEEE 754 floating-point square root: z = sqrt(a), rounded by rnd.
// Interface: Synopsys public template DW_fp_sqrt_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, rnd, z, status).
// sqrt(-0) = -0; sqrt of any other negative number (including -inf) is the
// canonical quiet NaN with status invalid.
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout, canonical NaN output, tininess after rounding, ieee_compliance = 0
// behaving like 1.
// Architecture: normalize, make the exponent even, integer square root of
// the scaled significand with a remainder sticky bit (cip_fp_isqrt_n, SRT),
// round.
module DW_fp_sqrt #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer TW = 2 * P + 2;                 // radicand bits: root of P+1 bits (P kept, a guard bit)
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  // the result exponent lies within [1, 2 bias] for every finite nonzero input when the bias exceeds the
  // significand width by 5 or more (fp16, bfloat16, fp32, fp64): the rounder needs no subnormal or overflow logic
  localparam integer NOEXC = ((1 << (exp_width - 1)) - 1 >= sig_width + 5) ? 1 : 0;

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [P-1:0] ma, mn;
  wire [EW-1:0] en;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mn), .en(en));

  // unbiased exponent k = en - bias; odd k: radicand doubled, k - 1
  wire [EW-1:0] k   = en - BIAS;
  wire          odd = k[0];
  wire [P:0]    madj = odd ? {mn, 1'b0} : {1'b0, mn};
  wire [TW-1:0] T = {madj, {(P+1){1'b0}}};
  wire [P:0]    root;
  wire          rst;
  // T is normalized (madj's top two bits are not both zero) except for a zero
  // input, whose result is overridden below: the SRT root applies.
  cip_fp_isqrt_n #(.W(TW)) u_sq (.x(T), .root(root), .st(rst));
  wire [EW-1:0] kh = k - {{(EW-1){1'b0}}, odd};
  wire [EW-1:0] E  = {kh[EW-1], kh[EW-1:1]} + BIAS;

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(P+1), .EW(EW), .NOEXC(NOEXC)) u_rnd (
    .s(1'b0), .E(E), .M(root), .st(rst), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire neg   = sa & ~za & ~na;
  wire nan_o = na | neg;
  wire inv   = qa | neg;
  wire inf_o = ~nan_o & ia;
  wire zer_o = ~nan_o & za;
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan
           : inf_o ? {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}}
           : zer_o ? a
           : zr;
  wire spec = nan_o | inf_o | zer_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                   inf_o | (~spec & nf), zer_o | (~spec & zf)};
endmodule
