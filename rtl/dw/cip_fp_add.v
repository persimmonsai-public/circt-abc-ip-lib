// cip_fp_add -- IEEE 754 addition/subtraction core shared by DW_fp_add,
// DW_fp_sub and DW_fp_addsub: z = a + b (sub = 0) or a - b (sub = 1),
// rounded once by rnd. Internal helper of the DW_fp_* family.
//
// Architecture: swap so |x| >= |y|, align y with guard/round bits and a
// jammed sticky bit, add or subtract, normalize by leading-zero count,
// round (cip_fp_rnd). Exact zero sums are +0, or -0 when rounding toward
// -inf (and -0 + -0 = -0). NaN results are the canonical quiet NaN.
module cip_fp_add #(parameter sig_width = 23, parameter exp_width = 8) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  input                          sub,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer AW = P + 4;                       // carry, P bits, G, R, S
  localparam integer CW = $clog2(AW + 1);
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;

  wire sa, sb0, za, zb, ia, ib, na, nb, qa, qb;
  wire [exp_width-1:0] ea, eb;
  wire [P-1:0] ma, mb;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb0), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  wire sb = sb0 ^ sub;
  wire esub = sa ^ sb;

  // order by magnitude (the encoding orders finite magnitudes)
  wire swap = b[W-2:0] > a[W-2:0];
  wire              sx = swap ? sb : sa;
  wire [exp_width-1:0] ex = swap ? eb : ea;
  wire [exp_width-1:0] ey = swap ? ea : eb;
  wire [P-1:0]      mx = swap ? mb : ma;
  wire [P-1:0]      my = swap ? ma : mb;

  wire [exp_width-1:0] dexp = ex - ey;
  wire [AW-2:0] yal;
  wire          yst;
  cip_fp_rsh #(.W(AW - 1), .SW(exp_width)) u_al (.a({my, 3'b000}), .sh(dexp), .y(yal), .st(yst));
  wire [AW-1:0] X = {1'b0, mx, 3'b000};
  wire [AW-1:0] Y = {1'b0, yal[AW-2:1], yal[0] | yst};
  wire [AW-1:0] R = esub ? (X - Y) : (X + Y);

  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(AW), .CW(CW)) u_lz (.a(R), .cnt(lz));
  wire [AW-1:0] Rn = R << lz;
  wire [EW-1:0] E  = {{(EW-exp_width){1'b0}}, ex} + 1'b1 - {{(EW-CW){1'b0}}, lz};

  wire rz = ~|R;
  wire zsign = esub ? (rnd == 3'd3) : sa;
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(AW), .EW(EW)) u_rnd (
    .s(rz ? zsign : sx), .E(E), .M(Rn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  // special operands
  wire nan_o = na | nb | (ia & ib & esub);
  wire inv   = qa | qb | (ia & ib & esub);
  wire inf_o = ~nan_o & (ia | ib);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire [W-1:0] infz = {ia ? sa : sb, {exp_width{1'b1}}, {sig_width{1'b0}}};
  assign z = nan_o ? qnan : inf_o ? infz : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & nf), ~spec & zf};
endmodule
