// DW_fp_mac -- IEEE 754 floating-point multiply-add: z = (a * b) + c,
// fused (the exact a*b+c is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_mac_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, b, c, rnd, z, status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, invalid for 0 * inf
// even when c is a quiet NaN, tininess after rounding, ieee_compliance = 0
// behaving like 1. An exact zero result is -0 only for (-0) + (-0)-type
// sums of two zeros of the same sign, or when rounding toward -inf.
// Architecture: exact P x P product of the significands as they are (a
// subnormal operand is not normalized first: the product then has leading
// zeros, which the final normalization removes), align c against it in a
// 3P+5-bit window (bits of c below the window, or a product far below c,
// become a jammed sticky bit), add/subtract, normalize, round.
// Without the input normalization the product's exponent ea + eb - bias can
// overstate its leading bit by up to P-1 positions (one subnormal operand;
// with two, c != 0 is always far above it and c = 0 leaves it exact): a
// product "far" below c by that estimate is far below it in fact, and a c far
// below the product still leaves at least three window bits under the
// product's P+2 leading bits, so the jammed sticky bit stays exact.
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
  wire [P-1:0] ma, mb, mc;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(sc), .e(ec), .m(mc), .zero(zc), .inf(ic), .nan(nc), .snan(qc));

  wire sp = sa ^ sb;
  wire pz = za | zb;
  wire esub = sp ^ sc;
  wire [2*P-1:0] prod = ma * mb;
  wire [EW-1:0] ecx = {{(EW-exp_width){1'b0}}, ec};
  wire [EW-1:0] ep0 = {{(EW-exp_width){1'b0}}, ea} + {{(EW-exp_width){1'b0}}, eb} - BIAS;  // product bit 2P-2: weight 2^(ep0-bias)
  // the alignment shift DMAX - delta (delta = ec - ep0, the distance of c above the product), formed in one
  // three-operand sum from the exponent fields: c is shifted right by cs0 = ea + eb - ec + DMAX - bias; cs0 < 0
  // means c lies more than DMAX above the product (product only a sticky bit)
  wire [EW-1:0] eax = {{(EW-exp_width){1'b0}}, ea};
  wire [EW-1:0] ebx = {{(EW-exp_width){1'b0}}, eb};
  wire [EW-1:0] cs0 = eax + ebx - ecx + (DMAX - BIAS);
  wire far = ~pz & ~zc & cs0[EW-1];
  wire [EW-1:0] ep = pz ? ecx : far ? (ecx - DMAX) : ep0;

  // product: bit 0 at window bit 3 (or one jammed bit when far)
  wire [AW-1:0] X = far ? {{(AW-1){1'b0}}, 1'b1} : {{(AW-2*P-3){1'b0}}, prod, 3'b000};
  // c: placed for delta = DMAX, then shifted right by DMAX - delta
  wire [EW-1:0] csh = (pz | zc) ? DMAX : far ? {EW{1'b0}} : cs0;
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
