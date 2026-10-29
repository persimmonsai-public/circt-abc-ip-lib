// DW_fp_sum4 -- IEEE 754 four-operand adder: z = a + b + c + d, fused (the
// exact sum is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_sum4_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch_type; ports a, b, c, d, rnd,
// z, status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, tininess after
// rounding, ieee_compliance = 0 behaving like 1, arch_type accepted and
// ignored. An exact zero sum is -0 only when all four operands are -0 or
// when rounding toward -inf.
// Architecture: exact fixed-point accumulation over the whole finite range.
// Each significand is shifted left by (biased exponent - 1) into a
// TW = P + 2^exp_width - 3 bit field, so every finite operand is held
// exactly (LSB = the smallest subnormal); the four signed terms are added
// exactly, and the magnitude is normalized and rounded once (cip_fp_fxr).
// No term is ever truncated, so cancellation between any of the operands
// leaves the exact remainder.
module DW_fp_sum4 #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter ieee_compliance = 0, parameter arch_type = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [sig_width+exp_width:0] c,
  input  [sig_width+exp_width:0] d,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer TW = P + (1 << exp_width) - 3;   // one exact term
  localparam integer AW = TW + 2;                     // sum of four

  wire sa, sb, sc, sd, za, zb, zc, zd, ia, ib, ic, id, na, nb, nc, nd, qa, qb, qc, qd;
  wire [exp_width-1:0] ea, eb, ec, ed;
  wire [P-1:0] ma, mb, mc, md;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(sc), .e(ec), .m(mc), .zero(zc), .inf(ic), .nan(nc), .snan(qc));
  cip_fp_dec #(sig_width, exp_width) u_dd (.a(d), .s(sd), .e(ed), .m(md), .zero(zd), .inf(id), .nan(nd), .snan(qd));

  // |x| = m * 2^(e - 1) * 2^(1 - bias - sig_width)
  wire [AW:0] ta = {{(AW+1-P){1'b0}}, ma} << (ea - 1'b1);
  wire [AW:0] tb = {{(AW+1-P){1'b0}}, mb} << (eb - 1'b1);
  wire [AW:0] tc = {{(AW+1-P){1'b0}}, mc} << (ec - 1'b1);
  wire [AW:0] td = {{(AW+1-P){1'b0}}, md} << (ed - 1'b1);
  wire [AW:0] sum = (sa ? -ta : ta) + (sb ? -tb : tb) + (sc ? -tc : tc) + (sd ? -td : td);
  wire        neg = sum[AW];
  wire [AW:0] mag = neg ? -sum : sum;
  wire [AW-1:0] R = mag[AW-1:0];

  wire rz = ~|R;
  wire same = (sa == sb) & (sb == sc) & (sc == sd);
  wire zsign = same ? sa : (rnd == 3'd3);
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_fxr #(.sig_width(sig_width), .exp_width(exp_width), .AW(AW), .ESH(AW - sig_width)) u_fx (
    .s(rz ? zsign : neg), .R(R), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire anan  = na | nb | nc | nd;
  wire pinf  = (ia & ~sa) | (ib & ~sb) | (ic & ~sc) | (id & ~sd);
  wire ninf  = (ia & sa) | (ib & sb) | (ic & sc) | (id & sd);
  wire nan_o = anan | (pinf & ninf);
  wire inv   = qa | qb | qc | qd | (~anan & pinf & ninf);
  wire inf_o = ~nan_o & (pinf | ninf);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan : inf_o ? {ninf, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & nf), ~spec & zf};
endmodule
