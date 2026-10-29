// DW_fp_dp2 -- IEEE 754 two-term dot product: z = (a * b) + (c * d),
// fused (the exact sum of the two exact products is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_dp2_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch_type; ports a, b, c, d, rnd,
// z, status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, invalid for 0 * inf
// in either product even when the other operands are NaN, tininess after
// rounding, ieee_compliance = 0 behaving like 1, arch_type accepted and
// ignored. An exact zero result takes the products' common sign when they
// agree, else +0 (-0 when rounding toward -inf).
// Architecture: normalize the four operands, two exact P x P products,
// order them by magnitude, align the smaller with guard/round bits and a
// jammed sticky bit, add/subtract, normalize, round.
module DW_fp_dp2 #(parameter sig_width = 23, parameter exp_width = 8,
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
  localparam integer Q  = 2 * P;                      // product width
  localparam integer AW = Q + 4;                      // carry, Q bits, G, R, S
  localparam integer CW = $clog2(AW + 1);
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire sa, sb, sc, sd, za, zb, zc, zd, ia, ib, ic, id, na, nb, nc, nd, qa, qb, qc, qd;
  wire [exp_width-1:0] ea, eb, ec, ed;
  wire [P-1:0] ma, mb, mc, md, mna, mnb, mnc, mnd;
  wire [EW-1:0] ena, enb, enc, end_;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(sc), .e(ec), .m(mc), .zero(zc), .inf(ic), .nan(nc), .snan(qc));
  cip_fp_dec #(sig_width, exp_width) u_dd (.a(d), .s(sd), .e(ed), .m(md), .zero(zd), .inf(id), .nan(nd), .snan(qd));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mna), .en(ena));
  cip_fp_norm #(sig_width, exp_width, EW) u_nb (.e(eb), .m(mb), .mn(mnb), .en(enb));
  cip_fp_norm #(sig_width, exp_width, EW) u_nc (.e(ec), .m(mc), .mn(mnc), .en(enc));
  cip_fp_norm #(sig_width, exp_width, EW) u_nd (.e(ed), .m(md), .mn(mnd), .en(end_));

  // products, normalized: value = 2^(e - bias) * p / 2^(Q-1)
  wire [Q-1:0] r1 = mna * mnb;
  wire [Q-1:0] r2 = mnc * mnd;
  wire [Q-1:0] p1 = r1[Q-1] ? r1 : {r1[Q-2:0], 1'b0};
  wire [Q-1:0] p2 = r2[Q-1] ? r2 : {r2[Q-2:0], 1'b0};
  wire [EW-1:0] e1 = ena + enb - BIAS + {{(EW-1){1'b0}}, r1[Q-1]};
  wire [EW-1:0] e2 = enc + end_ - BIAS + {{(EW-1){1'b0}}, r2[Q-1]};
  wire s1 = sa ^ sb, s2 = sc ^ sd;
  wire z1 = za | zb, z2 = zc | zd;
  wire esub = s1 ^ s2;

  wire gt2  = ($signed(e2) > $signed(e1)) | ((e2 == e1) & (p2 > p1));
  wire swap = z1 | (~z2 & gt2);
  wire          sx = swap ? s2 : s1;
  wire [EW-1:0] ex = swap ? e2 : e1;
  wire [EW-1:0] ey = swap ? e1 : e2;
  wire [Q-1:0]  px = swap ? p2 : p1;
  wire [Q-1:0]  py = swap ? (z1 ? {Q{1'b0}} : p1) : (z2 ? {Q{1'b0}} : p2);

  wire [EW-1:0] dexp = (z1 | z2) ? {EW{1'b0}} : (ex - ey);
  wire [AW-2:0] yal;
  wire          yst;
  cip_fp_rsh #(.W(AW - 1), .SW(EW)) u_al (.a({py, 3'b000}), .sh(dexp), .y(yal), .st(yst));
  wire [AW-1:0] X = {1'b0, (swap ? z2 : z1) ? {Q{1'b0}} : px, 3'b000};
  wire [AW-1:0] Y = {1'b0, yal[AW-2:1], yal[0] | yst};
  wire [AW-1:0] R = esub ? (X - Y) : (X + Y);

  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(AW), .CW(CW)) u_lz (.a(R), .cnt(lz));
  wire [AW-1:0] Rn = R << lz;
  wire [EW-1:0] E  = ex + 1'b1 - {{(EW-CW){1'b0}}, lz};

  wire rz = ~|R;
  wire zsign = esub ? (rnd == 3'd3) : s1;
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(AW), .EW(EW)) u_rnd (
    .s(rz ? zsign : sx), .E(E), .M(Rn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire zi1 = (ia & zb) | (za & ib);
  wire zi2 = (ic & zd) | (zc & id);
  wire i1 = ia | ib, i2 = ic | id;
  wire anan  = na | nb | nc | nd;
  wire nan_o = anan | zi1 | zi2 | (i1 & i2 & esub);
  wire inv   = qa | qb | qc | qd | zi1 | zi2 | (~anan & i1 & i2 & esub);
  wire inf_o = ~nan_o & (i1 | i2);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan : inf_o ? {i1 ? s1 : s2, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & nf), ~spec & zf};
endmodule
