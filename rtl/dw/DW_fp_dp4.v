// DW_fp_dp4 -- IEEE 754 4-term dot product: z = (a * b) + (c * d) + (e * f) + (g * h),
// fused (the exact sum of the 4 exact products is rounded once, by rnd).
// Interface: Synopsys public template DW_fp_dp4_inst.v (parameters
// sig_width, exp_width, ieee_compliance, arch_type; ports a, b, c, d, e, f, g, h, rnd,
// z, status).
// Library-defined (see doc/families/fp.md): fused single rounding, rnd
// encoding, status[7:0] layout, canonical NaN output, invalid for 0 * inf
// in any product even when other operands are NaN, invalid for +inf and
// -inf products together, tininess after rounding, ieee_compliance = 0
// behaving like 1, arch_type accepted and ignored. An exact zero result
// takes the products' common sign when they all agree, else +0 (-0 when
// rounding toward -inf).
// Architecture: exact fixed-point accumulation over the whole product
// range. Each exact P x P significand product is shifted left by
// (ex - 1) + (ey - 1) (biased exponents, subnormals at 1) into a
// TW = 2P + 2 * (2^exp_width - 3) bit field, whose LSB is the square of the
// smallest subnormal, so every finite product is held exactly. The signed
// products are added exactly and the magnitude is normalized and rounded
// once (cip_fp_fxr). Nothing is truncated before the final rounding, so any
// cancellation between products leaves the exact remainder.
module DW_fp_dp4 #(parameter sig_width = 23, parameter exp_width = 8,
                  parameter ieee_compliance = 0, parameter arch_type = 0) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [sig_width+exp_width:0] c,
  input  [sig_width+exp_width:0] d,
  input  [sig_width+exp_width:0] e,
  input  [sig_width+exp_width:0] f,
  input  [sig_width+exp_width:0] g,
  input  [sig_width+exp_width:0] h,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer TW = 2 * P + 2 * ((1 << exp_width) - 3);   // one exact product
  localparam integer AW = TW + 2;                                // sum of 4
  localparam integer BIAS = (1 << (exp_width - 1)) - 1;

  wire s_a, s_b, s_c, s_d, s_e, s_f, s_g, s_h;
  wire z_a, z_b, z_c, z_d, z_e, z_f, z_g, z_h;
  wire i_a, i_b, i_c, i_d, i_e, i_f, i_g, i_h;
  wire n_a, n_b, n_c, n_d, n_e, n_f, n_g, n_h;
  wire q_a, q_b, q_c, q_d, q_e, q_f, q_g, q_h;
  wire [exp_width-1:0] e_a, e_b, e_c, e_d, e_e, e_f, e_g, e_h;
  wire [P-1:0] m_a, m_b, m_c, m_d, m_e, m_f, m_g, m_h;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(s_a), .e(e_a), .m(m_a), .zero(z_a), .inf(i_a), .nan(n_a), .snan(q_a));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b), .s(s_b), .e(e_b), .m(m_b), .zero(z_b), .inf(i_b), .nan(n_b), .snan(q_b));
  cip_fp_dec #(sig_width, exp_width) u_dc (.a(c), .s(s_c), .e(e_c), .m(m_c), .zero(z_c), .inf(i_c), .nan(n_c), .snan(q_c));
  cip_fp_dec #(sig_width, exp_width) u_dd (.a(d), .s(s_d), .e(e_d), .m(m_d), .zero(z_d), .inf(i_d), .nan(n_d), .snan(q_d));
  cip_fp_dec #(sig_width, exp_width) u_de (.a(e), .s(s_e), .e(e_e), .m(m_e), .zero(z_e), .inf(i_e), .nan(n_e), .snan(q_e));
  cip_fp_dec #(sig_width, exp_width) u_df (.a(f), .s(s_f), .e(e_f), .m(m_f), .zero(z_f), .inf(i_f), .nan(n_f), .snan(q_f));
  cip_fp_dec #(sig_width, exp_width) u_dg (.a(g), .s(s_g), .e(e_g), .m(m_g), .zero(z_g), .inf(i_g), .nan(n_g), .snan(q_g));
  cip_fp_dec #(sig_width, exp_width) u_dh (.a(h), .s(s_h), .e(e_h), .m(m_h), .zero(z_h), .inf(i_h), .nan(n_h), .snan(q_h));

  // |x * y| = mx * my * 2^((ex - 1) + (ey - 1)) * 2^(2 * (1 - bias - sig_width))
  wire [2*P-1:0]     r0 = m_a * m_b;
  wire [exp_width:0] h0 = {1'b0, e_a} + {1'b0, e_b} - 2'd2;
  wire [AW:0]        t0 = {{(AW+1-2*P){1'b0}}, r0} << h0;
  wire               p0 = s_a ^ s_b;
  wire [2*P-1:0]     r1 = m_c * m_d;
  wire [exp_width:0] h1 = {1'b0, e_c} + {1'b0, e_d} - 2'd2;
  wire [AW:0]        t1 = {{(AW+1-2*P){1'b0}}, r1} << h1;
  wire               p1 = s_c ^ s_d;
  wire [2*P-1:0]     r2 = m_e * m_f;
  wire [exp_width:0] h2 = {1'b0, e_e} + {1'b0, e_f} - 2'd2;
  wire [AW:0]        t2 = {{(AW+1-2*P){1'b0}}, r2} << h2;
  wire               p2 = s_e ^ s_f;
  wire [2*P-1:0]     r3 = m_g * m_h;
  wire [exp_width:0] h3 = {1'b0, e_g} + {1'b0, e_h} - 2'd2;
  wire [AW:0]        t3 = {{(AW+1-2*P){1'b0}}, r3} << h3;
  wire               p3 = s_g ^ s_h;
  wire [AW:0] sum = (p0 ? -t0 : t0) + (p1 ? -t1 : t1) + (p2 ? -t2 : t2) + (p3 ? -t3 : t3);
  wire        neg = sum[AW];
  wire [AW:0] mag = neg ? -sum : sum;
  wire [AW-1:0] R = mag[AW-1:0];

  wire rz = ~|R;
  wire same = (p0 == p1) & (p1 == p2) & (p2 == p3);
  wire zsign = same ? p0 : (rnd == 3'd3);
  wire [W-1:0] zr;
  wire hg, tn, ix, zo, io;
  cip_fp_fxr #(.sig_width(sig_width), .exp_width(exp_width), .AW(AW),
               .ESH(AW + 1 - BIAS - 2 * sig_width)) u_fx (
    .s(rz ? zsign : neg), .R(R), .rnd(rnd),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zo), .inf(io));

  wire zi0 = (i_a & z_b) | (z_a & i_b);
  wire pi0 = i_a | i_b;
  wire zi1 = (i_c & z_d) | (z_c & i_d);
  wire pi1 = i_c | i_d;
  wire zi2 = (i_e & z_f) | (z_e & i_f);
  wire pi2 = i_e | i_f;
  wire zi3 = (i_g & z_h) | (z_g & i_h);
  wire pi3 = i_g | i_h;
  wire anan  = n_a | n_b | n_c | n_d | n_e | n_f | n_g | n_h;
  wire zi    = zi0 | zi1 | zi2 | zi3;
  wire pinf  = (pi0 & ~p0) | (pi1 & ~p1) | (pi2 & ~p2) | (pi3 & ~p3);
  wire ninf  = (pi0 & p0) | (pi1 & p1) | (pi2 & p2) | (pi3 & p3);
  wire nan_o = anan | zi | (pinf & ninf);
  wire inv   = q_a | q_b | q_c | q_d | q_e | q_f | q_g | q_h | zi | (~anan & pinf & ninf);
  wire inf_o = ~nan_o & (pinf | ninf);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan : inf_o ? {ninf, {exp_width{1'b1}}, {sig_width{1'b0}}} : zr;
  wire spec = nan_o | inf_o;
  assign status = {2'b00, ~spec & ix, ~spec & hg, ~spec & tn, inv, inf_o | (~spec & io), ~spec & zo};
endmodule
