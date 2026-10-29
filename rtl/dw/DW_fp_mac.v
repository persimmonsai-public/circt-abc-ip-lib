// DW_fp_mac -- IEEE 754 floating-point multiply-add: z = (a * b) + c,
// fused (the exact a*b+c is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_mac_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, b, c, rnd, z, status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, invalid for 0 * inf
// even when c is a quiet NaN, tininess after rounding, ieee_compliance = 0
// behaving like 1. An exact zero result is -0 only for (-0) + (-0)-type
// sums of two zeros of the same sign, or when rounding toward -inf.
// Architecture: normalize a and b, exact P x P product, align c against it
// in a 3P+5-bit window (bits of c below the window, or a product far below
// c, become a jammed sticky bit), add/subtract, normalize, round.
module DW_fp_mac #(parameter sig_width = 23, parameter exp_width = 8,
                   parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [sig_width+exp_width:0] c,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer AW = 3 * P + 5;                  // window
  localparam integer CW = $clog2(AW + 1);
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  localparam [EW-1:0] DMAX = P + 2;                   // c above the product by more: product -> sticky

  wire sa, sb, sc, za, zb, zc, ia, ib, ic, na, nb, nc, qa, qb, qc;
  wire [exp_width-1:0] ea, eb, ec;
  wire [P-1:0] ma, mb, mc, mna, mnb;
  wire [EW-1:0] ena, enb;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(sc), .e(ec), .m(mc), .zero(zc), .inf(ic), .nan(nc), .snan(qc));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mna), .en(ena));
  cip_fp_norm #(sig_width, exp_width, EW) u_nb (.e(eb), .m(mb), .mn(mnb), .en(enb));

  wire sp = sa ^ sb;
  wire pz = za | zb;
  wire esub = sp ^ sc;
  wire [2*P-1:0] prod = mna * mnb;
  wire [EW-1:0] ecx = {{(EW-exp_width){1'b0}}, ec};
  wire [EW-1:0] ep0 = ena + enb - BIAS;                // product bit 2P-2 has weight 2^(ep0-bias)
  wire [EW-1:0] dl0 = ecx - ep0;
  wire far = ~pz & ~zc & ($signed(dl0) > $signed(DMAX));   // product only a sticky bit
  wire [EW-1:0] delta = (pz | zc) ? {EW{1'b0}} : far ? DMAX : dl0;
  wire [EW-1:0] ep = pz ? ecx : far ? (ecx - DMAX) : ep0;

  // product: bit 0 at window bit 3 (or one jammed bit when far)
  wire [AW-1:0] X = far ? {{(AW-1){1'b0}}, 1'b1} : {{(AW-2*P-3){1'b0}}, prod, 3'b000};
  // c: placed for delta = DMAX, then shifted right by DMAX - delta
  wire [EW-1:0] csh = DMAX - delta;
  wire [AW-1:0] cal;
  wire          cst;
  cip_fp_rsh #(.W(AW), .SW(EW)) u_al (.a({1'b0, mc, {(2*P+4){1'b0}}}), .sh(csh), .y(cal), .st(cst));
  wire [AW-1:0] Y = {cal[AW-1:1], cal[0] | cst};

  wire [AW:0] dif = {1'b0, X} - {1'b0, Y};
  wire        yge = dif[AW];                          // Y > X
  wire [AW-1:0] R = ~esub ? (X + Y) : yge ? (Y - X) : dif[AW-1:0];
  wire          s = esub & yge ? sc : sp;

  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(AW), .CW(CW)) u_lz (.a(R), .cnt(lz));
  wire [AW-1:0] Rn = R << lz;
  wire [EW-1:0] E  = ep + (P + 3) - {{(EW-CW){1'b0}}, lz};

  wire rz = ~|R;
  wire zsign = (pz & zc & ~esub) ? sp : (rnd == 3'd3);
  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(AW), .EW(EW)) u_rnd (
    .s(rz ? zsign : s), .E(E), .M(Rn), .st(1'b0), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire zinf  = (ia & zb) | (za & ib);
  wire pinf  = ia | ib;
  wire nan_o = na | nb | nc | zinf | (pinf & ic & esub);
  wire inv   = qa | qb | qc | zinf | (~na & ~nb & ~nc & pinf & ic & esub);
  wire inf_o = ~nan_o & (pinf | ic);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan : inf_o ? {pinf ? sp : sc, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & nf), ~spec & zf};
endmodule
