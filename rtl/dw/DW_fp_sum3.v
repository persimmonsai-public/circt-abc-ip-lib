// DW_fp_sum3 -- IEEE 754 three-operand adder: z = a + b + c, fused (the
// exact sum is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_sum3_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch_type; ports a, b, c, rnd, z,
// status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, tininess after
// rounding, ieee_compliance = 0 behaving like 1, arch_type accepted and
// ignored. An exact zero sum is -0 only when all three operands are -0 or
// when rounding toward -inf.
// Architecture: order the operands by magnitude, x >= y >= w. x and y are
// placed exactly in a window reaching 2P+6 bits below x's LSB; w is
// aligned into it and its bits below the window are jammed into a sticky
// bit. When y lies more than P+3 binades below x, y + w is replaced by one
// jammed bit carrying y's sign (it cannot reach x's guard bit). When
// y = -x exactly, the result is w itself.
module DW_fp_sum3 #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter ieee_compliance = 0, parameter arch_type = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [sig_width+exp_width:0] c,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer L  = 2 * P + 6;                  // window bits below x's LSB
  localparam integer AW = L + P + 2;                  // + 2 carry bits
  localparam integer CW = $clog2(AW + 1);
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam integer T  = P + 3;

  wire sa, sb, sc, za, zb, zc, ia, ib, ic, na, nb, nc, qa, qb, qc;
  wire [exp_width-1:0] ea, eb, ec;
  wire [P-1:0] ma, mb, mc;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(sc), .e(ec), .m(mc), .zero(zc), .inf(ic), .nan(nc), .snan(qc));

  // magnitude order, ties by position: rank 0 = largest
  wire ab = a[W-2:0] >= b[W-2:0];
  wire ac = a[W-2:0] >= c[W-2:0];
  wire bc = b[W-2:0] >= c[W-2:0];
  wire [1:0] ra = {1'b0, ~ab} + {1'b0, ~ac};
  wire [1:0] rb = {1'b0, ab} + {1'b0, ~bc};
  wire x_a = (ra == 2'd0), x_b = (rb == 2'd0);
  wire w_a = (ra == 2'd2), w_b = (rb == 2'd2);
  wire y_a = (ra == 2'd1), y_b = (rb == 2'd1);
  wire                 sx = x_a ? sa : x_b ? sb : sc;
  wire                 sy = y_a ? sa : y_b ? sb : sc;
  wire                 sw = w_a ? sa : w_b ? sb : sc;
  wire [exp_width-1:0] ex = x_a ? ea : x_b ? eb : ec;
  wire [exp_width-1:0] ey = y_a ? ea : y_b ? eb : ec;
  wire [exp_width-1:0] ew = w_a ? ea : w_b ? eb : ec;
  wire [P-1:0]         mx = x_a ? ma : x_b ? mb : mc;
  wire [P-1:0]         my = y_a ? ma : y_b ? mb : mc;
  wire [P-1:0]         mw = w_a ? ma : w_b ? mb : mc;
  wire [W-2:0]         gx = x_a ? a[W-2:0] : x_b ? b[W-2:0] : c[W-2:0];
  wire [W-2:0]         gy = y_a ? a[W-2:0] : y_b ? b[W-2:0] : c[W-2:0];
  wire [W-1:0]         wv = w_a ? a : w_b ? b : c;

  wire [exp_width-1:0] dxy = ex - ey;
  wire [exp_width-1:0] dxw = ex - ew;
  wire far = dxy > T;

  wire [AW-1:0] X = {2'b00, mx, {L{1'b0}}};
  wire [AW-3:0] yal, wal;
  wire          yst, wst;
  cip_fp_rsh #(.W(AW - 2), .SW(exp_width)) u_ay (.a({my, {L{1'b0}}}), .sh(dxy), .y(yal), .st(yst));
  cip_fp_rsh #(.W(AW - 2), .SW(exp_width)) u_aw (.a({mw, {L{1'b0}}}), .sh(dxw), .y(wal), .st(wst));
  // far: y + w as one jammed bit with y's sign (zero only if w = -y)
  wire jam_far = (|gy) & ~(((wv[W-2:0]) == gy) & (sw != sy));
  wire [AW-1:0] Y = far ? {{(AW-1){1'b0}}, jam_far} : {2'b00, yal};
  wire [AW-1:0] Wt = far ? {AW{1'b0}} : {2'b00, wal[AW-3:1], wal[0] | wst};

  // signed sum (AW+1 bits: the magnitudes stay below 2^AW)
  wire [AW:0] xs = sx ? -{1'b0, X} : {1'b0, X};
  wire [AW:0] ys = sy ? -{1'b0, Y} : {1'b0, Y};
  wire [AW:0] ws = sw ? -{1'b0, Wt} : {1'b0, Wt};
  wire [AW:0] sum = xs + ys + ws;
  wire        neg = sum[AW];
  wire [AW:0] mag = neg ? -sum : sum;
  wire [AW-1:0] R = mag[AW-1:0];

  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(AW), .CW(CW)) u_lz (.a(R), .cnt(lz));
  wire [AW-1:0] Rn = R << lz;
  wire [EW-1:0] E  = {{(EW-exp_width){1'b0}}, ex} + 2'd2 - {{(EW-CW){1'b0}}, lz};

  wire rz = ~|R;
  wire same = (sa == sb) & (sb == sc);
  wire zsign = same ? sa : (rnd == 3'd3);
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(AW), .EW(EW)) u_rnd (
    .s(rz ? zsign : neg), .E(E), .M(Rn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  // y = -x exactly: the sum is w (exact)
  wire cancel = (|gx) & (gx == gy) & (sx != sy);
  wire w_zero = ~|wv[W-2:0];
  wire w_sub  = ~|wv[W-2:sig_width] & ~w_zero;
  wire [W-1:0] zc_ = w_zero ? {rnd == 3'd3, {(W-1){1'b0}}} : wv;

  wire anan  = na | nb | nc;
  wire pinf  = (ia & ~sa) | (ib & ~sb) | (ic & ~sc);
  wire ninf  = (ia & sa) | (ib & sb) | (ic & sc);
  wire nan_o = anan | (pinf & ninf);
  wire inv   = qa | qb | qc | (~anan & pinf & ninf);
  wire inf_o = ~nan_o & (pinf | ninf);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire c_o = ~nan_o & ~inf_o & cancel;
  assign z = nan_o ? qnan : inf_o ? {ninf, {exp_width{1'b1}}, {sig_width{1'b0}}} : c_o ? zc_ : zr;
  wire spec = nan_o | inf_o | c_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, (c_o & w_sub) | (~spec & tn), inv,
                   inf_o | (~spec & nf), (c_o & w_zero) | (~spec & zf)};
endmodule
