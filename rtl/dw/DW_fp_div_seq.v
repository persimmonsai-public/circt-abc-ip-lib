// DW_fp_div_seq -- sequential (multi-cycle) IEEE 754 divider: z = a / b,
// rounded by rnd; z and status equal DW_fp_div's for the same a, b, rnd.
// Interface: Synopsys public template DW_fp_div_seq_inst.v (parameters
// sig_width, exp_width, ieee_compliance, num_cyc, rst_mode, input_mode,
// output_mode, early_start, internal_reg; ports a, b, rnd, clk, rst_n,
// start, z, status, complete). There is no hold input.
// Handshake (library-defined; the public material gives the names only):
//   start = 1 at a rising edge begins a new operation, aborting any
//     operation in progress.
//   complete = 1 when no operation is in progress. An operation started at
//     edge t completes at edge t + num_cyc - 1 (early_start = 0) or
//     t + num_cyc - 2 (early_start = 1: the first step is done in the start
//     cycle from the live a/b). Legal num_cyc: 3 to 2 * sig_width + 3.
//   input_mode = 1: a, b and rnd are registered at the start edge.
//     input_mode = 0: they are read directly and must be held stable until
//     complete (and, with output_mode = 0, for as long as z is read).
//   output_mode = 1: z and status are registers, loaded when the operation
//     completes; they hold the last result (0 after reset) while a new one
//     is computed. output_mode = 0: z and status are computed from the
//     working registers and are valid only while complete = 1 after an
//     operation.
//   rst_mode = 0: asynchronous reset; 1: synchronous (rst_n active low).
//   internal_reg, ieee_compliance: accepted and ignored (ieee_compliance = 0
//     behaves like 1, as in DW_fp_div).
// Library-defined results: as DW_fp_div (rnd encoding, status layout with
// status[7] = divide by zero, canonical NaN, tininess after rounding).
// Architecture: restoring significand division of the normalized operands
// (two rows at a time, radix 4, against y, 2y and a registered 3y),
// KB = ceil((P+3) / (num_cyc-1)) quotient bits per step, the remainder and
// partial quotient held in registers; the last step's quotient (S * KB
// bits) and remainder sticky go through the shared rounder (cip_fp_rnd).
// The operands are normalized once, from the pins at the start edge: the
// normalized divisor and the result exponent are held in registers (and, with
// early_start = 0, the normalized dividend is loaded into the remainder
// register), so a step is only the KB rows and the result only the rounding.
module DW_fp_div_seq #(parameter sig_width = 23, parameter exp_width = 8,
                       parameter ieee_compliance = 0, parameter num_cyc = 4,
                       parameter rst_mode = 0, parameter input_mode = 1,
                       parameter output_mode = 1, parameter early_start = 0,
                       parameter internal_reg = 1) (
  input  [sig_width+exp_width:0] a,
  input  [sig_width+exp_width:0] b,
  input  [2:0]                   rnd,
  input                          clk,
  input                          rst_n,
  input                          start,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status,
  output                         complete
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer S  = num_cyc - 1;              // steps per operation
  localparam integer KB = (P + 3 + S - 1) / S;      // quotient bits per step
  localparam integer QW = S * KB;                   // quotient bits, >= P + 3
  localparam integer CW = $clog2(S + 1);
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  localparam [CW-1:0] SC = S;

  reg [W-1:0]  a_q, b_q, z_q;
  reg [2:0]    rnd_q;
  reg [QW-1:0] q;
  reg [P-1:0]  r;
  reg [CW-1:0] cnt;
  reg [P-1:0]  yq;                                  // normalized divisor
  reg [P+1:0]  y3q;                                 // 3 times the normalized divisor
  reg [EW-1:0] eq;                                  // result exponent before the quotient's normalization
  reg [7:0]    st_q;

  wire [W-1:0] a_op   = (input_mode != 0) ? a_q : a;
  wire [W-1:0] b_op   = (input_mode != 0) ? b_q : b;
  wire [2:0]   rnd_op = (input_mode != 0) ? rnd_q : rnd;

  // ---- one step: KB restoring quotient bits. At an early-start edge it
  // works on the live operands; otherwise the first step starts from x = |a|'s
  // normalized significand (loaded into r at the start edge), later ones from
  // the doubled remainder, always against the registered divisor yq.
  wire         es   = start & (early_start != 0);
  // the operands as they are at the start edge: the pins (registered into
  // a_q / b_q at that edge with input_mode = 1, held with input_mode = 0)
  wire [W-1:0] a_st = a;
  wire [W-1:0] b_st = b;
  wire s0a, s0b, z0a, z0b, i0a, i0b, n0a, n0b, q0a, q0b;
  wire [exp_width-1:0] e0a, e0b;
  wire [P-1:0] m0a, m0b, x0, y0;
  wire [EW-1:0] f0a, f0b;
  cip_fp_dec #(sig_width, exp_width) u_sa (.a(a_st), .s(s0a), .e(e0a), .m(m0a), .zero(z0a), .inf(i0a), .nan(n0a), .snan(q0a));
  cip_fp_dec #(sig_width, exp_width) u_sb (.a(b_st), .s(s0b), .e(e0b), .m(m0b), .zero(z0b), .inf(i0b), .nan(n0b), .snan(q0b));
  cip_fp_norm #(sig_width, exp_width, EW) u_xa (.e(e0a), .m(m0a), .mn(x0), .en(f0a));
  cip_fp_norm #(sig_width, exp_width, EW) u_xb (.e(e0b), .m(m0b), .mn(y0), .en(f0b));
  // b = 0 would leave the divisor without its MSB; it is a special case below
  wire [P-1:0]  y_st  = z0b ? {1'b1, {(P-1){1'b0}}} : y0;
  wire [EW-1:0] e_st  = f0a - f0b + BIAS;
  wire [P-1:0]  y     = es ? y_st : yq;
  wire [CW-1:0] c_in  = start ? SC : cnt;
  wire          first = (c_in == SC);
  wire [P:0]    rr [0:KB];
  wire [P-1:0]  rm [1:KB];
  wire [KB-1:0] qb;
  assign rr[0] = es ? {1'b0, x0} : first ? {1'b0, r} : {r, 1'b0};
  // rows in pairs (radix 4: R = 2 rr against y, 2y and 3y in parallel, the
  // same two quotient bits and remainder as two restoring rows), a last
  // single row when KB is odd
  wire [P+1:0] y3 = es ? ({2'b00, y_st} + {1'b0, y_st, 1'b0}) : y3q;
  genvar j;
  generate
    for (j = 0; j + 1 < KB; j = j + 2) begin : g_pair
      wire [P+2:0] R  = {1'b0, rr[j], 1'b0};
      wire [P+2:0] t1 = R - {3'b000, y};
      wire [P+2:0] t2 = R - {2'b00, y, 1'b0};
      wire [P+2:0] t3 = R - {1'b0, y3};
      wire b1 = ~t2[P+2];
      wire b2 = b1 ? ~t3[P+2] : ~t1[P+2];
      assign qb[KB-1-j]   = b1;
      assign qb[KB-2-j]   = b2;
      assign rm[j + 1]    = {P{1'b0}};                  // not used
      assign rr[j + 1]    = {(P+1){1'b0}};
      assign rm[j + 2]    = b1 ? (b2 ? t3[P-1:0] : t2[P-1:0]) : (b2 ? t1[P-1:0] : R[P-1:0]);
      assign rr[j + 2]    = {rm[j + 2], 1'b0};
    end
    if (KB % 2 == 1) begin : g_last
      wire [P+1:0] d = {1'b0, rr[KB-1]} - {2'b00, y};
      assign qb[0]   = ~d[P+1];
      assign rm[KB]  = d[P+1] ? rr[KB-1][P-1:0] : d[P-1:0];
      assign rr[KB]  = {rm[KB], 1'b0};
    end
  endgenerate
  wire [QW+KB-1:0] qcat   = {(first ? {QW{1'b0}} : q), qb};
  wire [QW-1:0]    q_step = qcat[QW-1:0];
  wire [P-1:0]     r_step = rm[KB];

  // ---- result: from the step result when z is registered (it is loaded
  // at the completing edge), from the working registers otherwise
  wire [QW-1:0] fq = (output_mode != 0) ? q_step : q;
  wire [P-1:0]  fr = (output_mode != 0) ? r_step : r;
  wire sa, sb, za, zb, ia, ib, na, nb, qa, qb_;
  wire [exp_width-1:0] ea, eb;
  wire [P-1:0] ma, mb;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a_op), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_dec #(sig_width, exp_width) u_db (.a(b_op), .s(sb), .e(eb), .m(mb), .zero(zb), .inf(ib), .nan(nb), .snan(qb_));
  wire          top = fq[QW-1];
  wire [QW-1:0] qn  = top ? fq : {fq[QW-2:0], 1'b0};
  wire [EW-1:0] E   = eq - {{(EW-1){1'b0}}, ~top};
  wire s = sa ^ sb;

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(QW), .EW(EW)) u_rnd (
    .s(s), .E(E), .M(qn), .st(|fr), .rnd(rnd_op),
    .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));

  wire nan_o = na | nb | (za & zb) | (ia & ib);
  wire inv   = qa | qb_ | (za & zb) | (ia & ib);
  wire dz    = ~nan_o & zb & ~za & ~ia;
  wire inf_o = ~nan_o & (ia | zb);
  wire zer_o = ~nan_o & (za | ib);
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  wire [W-1:0] f_z = nan_o ? qnan
                   : inf_o ? {s, {exp_width{1'b1}}, {sig_width{1'b0}}}
                   : zer_o ? {s, {(W-1){1'b0}}}
                   : zr;
  wire spec = nan_o | inf_o | zer_o;
  wire [7:0] f_st = {dz, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                     inf_o | (~spec & nf), zer_o | (~spec & zf)};

  // ---- control
  wire busy = (cnt != 0);
  wire adv  = ~start & busy;
  wire fin  = adv && (cnt == 1);
  wire [W-1:0]  a_d   = start ? a : a_q;
  wire [W-1:0]  b_d   = start ? b : b_q;
  wire [2:0]    rnd_d = start ? rnd : rnd_q;
  wire [QW-1:0] q_d   = start ? ((early_start != 0) ? q_step : {QW{1'b0}})
                      : (adv ? q_step : q);
  wire [P-1:0]  r_d   = start ? ((early_start != 0) ? r_step : x0)
                      : (adv ? r_step : r);
  wire [P-1:0]  yq_d  = start ? y_st : yq;
  wire [P+1:0]  y3q_d = start ? ({2'b00, y_st} + {1'b0, y_st, 1'b0}) : y3q;
  wire [EW-1:0] eq_d  = start ? e_st : eq;
  wire [CW-1:0] cnt_d = start ? ((early_start != 0) ? SC - 1'b1 : SC)
                      : (adv ? cnt - 1'b1 : cnt);
  wire [W-1:0]  z_d   = fin ? f_z : z_q;
  wire [7:0]    st_d  = fin ? f_st : st_q;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          a_q <= {W{1'b0}}; b_q <= {W{1'b0}}; rnd_q <= 3'b000;
          q <= {QW{1'b0}}; r <= {P{1'b0}}; cnt <= {CW{1'b0}};
          yq <= {P{1'b0}}; y3q <= {(P+2){1'b0}}; eq <= {EW{1'b0}};
          z_q <= {W{1'b0}}; st_q <= 8'h00;
        end else begin
          a_q <= a_d; b_q <= b_d; rnd_q <= rnd_d;
          q <= q_d; r <= r_d; cnt <= cnt_d;
          yq <= yq_d; y3q <= y3q_d; eq <= eq_d;
          z_q <= z_d; st_q <= st_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          a_q <= {W{1'b0}}; b_q <= {W{1'b0}}; rnd_q <= 3'b000;
          q <= {QW{1'b0}}; r <= {P{1'b0}}; cnt <= {CW{1'b0}};
          yq <= {P{1'b0}}; y3q <= {(P+2){1'b0}}; eq <= {EW{1'b0}};
          z_q <= {W{1'b0}}; st_q <= 8'h00;
        end else begin
          a_q <= a_d; b_q <= b_d; rnd_q <= rnd_d;
          q <= q_d; r <= r_d; cnt <= cnt_d;
          yq <= yq_d; y3q <= y3q_d; eq <= eq_d;
          z_q <= z_d; st_q <= st_d;
        end
    end
  endgenerate

  assign complete = ~busy;
  assign z        = (output_mode != 0) ? z_q : f_z;
  assign status   = (output_mode != 0) ? st_q : f_st;
endmodule
