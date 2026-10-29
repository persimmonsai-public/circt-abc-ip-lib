// DW_fp_square -- IEEE 754 floating-point square: z = a * a, rounded by rnd.
// Interface: Synopsys public template DW_fp_square_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, rnd, z, status).
// Library-defined (see doc/families/fp.md): rnd encoding, status[7:0]
// layout, canonical NaN output, tininess after rounding, ieee_compliance = 0
// behaving like 1. Every non-NaN result is positive: (-0)^2 = +0,
// (-inf)^2 = +inf.
// Architecture: one decoder and normalizer, P x P square, one-bit
// normalize, round (cip_fp_rnd).
module DW_fp_square #(parameter sig_width = 23, parameter exp_width = 8,
                      parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [P-1:0] ma, mn;
  wire [EW-1:0] en;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mn), .en(en));

  wire [2*P-1:0] sq  = mn * mn;
  wire           top = sq[2*P-1];
  wire [2*P-1:0] sn  = top ? sq : {sq[2*P-2:0], 1'b0};
  wire [EW-1:0]  E   = en + en - BIAS + {{(EW-1){1'b0}}, top};

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(2*P), .EW(EW)) u_rnd (
    .s(1'b0), .E(E), .M(sn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire inf_o = ~na & ia;
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = na ? qnan : inf_o ? {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = na | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, qa, inf_o | (~spec & nf), ~spec & zf};
endmodule
