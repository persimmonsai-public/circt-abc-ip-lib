// Specification checkers for the datapath family (doc/families/dp.md):
// sums of products, duplex arithmetic, shifters, leading-digit detectors,
// normalizers.
//
// Each <IP>_chk instantiates the block and recomputes what it must output,
// written independently of the implementation: integer arithmetic, one-
// position-at-a-time shift loops, MSB-first scans, or a defining property.
// `ok` is proven constant 1 by SAT over all inputs, or checked by random
// simulation for configurations listed as sim_only. Every library-defined
// behaviour of doc/families/dp.md is pinned here.

// ---------------------------------------------------------------- arithmetic

module DW02_prod_sum_chk #(parameter A_width = 5, parameter B_width = 5,
                           parameter num_inputs = 3, parameter SUM_width = 12) (
  input [num_inputs*A_width-1:0] A, input [num_inputs*B_width-1:0] B, input TC, output ok);
  wire [SUM_width-1:0] SUM;
  DW02_prod_sum #(A_width, B_width, num_inputs, SUM_width) dut (.A(A), .B(B), .TC(TC), .SUM(SUM));
  localparam integer W = A_width + B_width + num_inputs + SUM_width;
  reg signed [W-1:0] x, y, e;
  reg [A_width-1:0] ai; reg [B_width-1:0] bi;
  integer i;
  always @* begin
    e = 0;
    for (i = 0; i < num_inputs; i = i + 1) begin
      ai = A >> (i * A_width);
      bi = B >> (i * B_width);
      x = TC ? $signed(ai) : $signed({1'b0, ai});
      y = TC ? $signed(bi) : $signed({1'b0, bi});
      e = e + x * y;
    end
  end
  assign ok = (SUM == e[SUM_width-1:0]);
endmodule

module DW02_prod_sum1_chk #(parameter A_width = 5, parameter B_width = 5,
                            parameter SUM_width = 11) (
  input [A_width-1:0] A, input [B_width-1:0] B, input [SUM_width-1:0] C, input TC, output ok);
  wire [SUM_width-1:0] SUM;
  DW02_prod_sum1 #(A_width, B_width, SUM_width) dut (.A(A), .B(B), .C(C), .TC(TC), .SUM(SUM));
  localparam integer W = A_width + B_width + SUM_width + 2;
  wire signed [W-1:0] x = TC ? $signed(A) : $signed({1'b0, A});
  wire signed [W-1:0] y = TC ? $signed(B) : $signed({1'b0, B});
  wire signed [W-1:0] e = x * y + $signed({1'b0, C});
  assign ok = (SUM == e[SUM_width-1:0]);
endmodule

module DW_squarep_chk #(parameter width = 8) (input [width-1:0] a, input tc, output ok);
  wire [2*width-1:0] out0, out1;
  DW_squarep #(width) dut (.a(a), .tc(tc), .out0(out0), .out1(out1));
  wire signed [2*width-1:0] sp = $signed(a) * $signed(a);
  wire [2*width-1:0] up = a * a;
  wire [2*width-1:0] got = out0 + out1;
  assign ok = got == (tc ? sp : up);
endmodule

// One lane of the duplex adder, as integers (see DW_addsub_dx.v):
// returns {carry/borrow, 32-bit two's complement result}.
module DW_addsub_dx_chk #(parameter width = 24, parameter p1_width = 8) (
  input [width-1:0] a, b, input ci1, ci2, addsub, tc, sat, avg, dplx, output ok);
  wire [width-1:0] sum; wire co1, co2;
  DW_addsub_dx #(width, p1_width) dut (.a(a), .b(b), .ci1(ci1), .ci2(ci2), .addsub(addsub),
    .tc(tc), .sat(sat), .avg(avg), .dplx(dplx), .sum(sum), .co1(co1), .co2(co2));
  localparam integer P2 = width - p1_width;
  function [32:0] lane;
    input integer xu, yu, n;
    input ci, sub, tc, sat, avg;
    integer xv, yv, e, lo, hi;
    reg c;
    begin
      xv = (tc && xu >= (1 << (n - 1))) ? xu - (1 << n) : xu;
      yv = (tc && yu >= (1 << (n - 1))) ? yu - (1 << n) : yu;
      e  = sub ? xv - yv - ci : xv + yv + ci;
      if (avg) e = e >>> 1;                    // floor(e / 2)
      lo = tc ? -(1 << (n - 1)) : 0;
      hi = tc ? (1 << (n - 1)) - 1 : (1 << n) - 1;
      if (sat && e > hi) e = hi;
      if (sat && e < lo) e = lo;
      c = sub ? (xu < yu + ci) : (xu + yu + ci >= (1 << n));
      lane = {c, e};
    end
  endfunction
  wire [32:0] f = lane(a, b, width, ci1, addsub, tc, sat, avg);
  wire [32:0] l = lane(a[p1_width-1:0], b[p1_width-1:0], p1_width, ci1, addsub, tc, sat, avg);
  wire [32:0] h = lane(a[width-1:p1_width], b[width-1:p1_width], P2, ci2, addsub, tc, sat, avg);
  wire [width-1:0] e_sum = dplx ? {h[P2-1:0], l[p1_width-1:0]} : f[width-1:0];
  assign ok = (sum == e_sum) && (co1 == (dplx & l[32])) && (co2 == (dplx ? h[32] : f[32]));
endmodule

module DW_cmp_dx_chk #(parameter width = 24, parameter p1_width = 16) (
  input [width-1:0] a, b, input tc, dplx, output ok);
  wire lt1, eq1, gt1, lt2, eq2, gt2;
  DW_cmp_dx #(width, p1_width) dut (.a(a), .b(b), .tc(tc), .dplx(dplx),
    .lt1(lt1), .eq1(eq1), .gt1(gt1), .lt2(lt2), .eq2(eq2), .gt2(gt2));
  localparam integer P2 = width - p1_width;
  wire [p1_width-1:0] al = a[p1_width-1:0], bl = b[p1_width-1:0];
  wire [P2-1:0]       ah = a[width-1:p1_width], bh = b[width-1:p1_width];
  // part 1: signed only in duplex mode
  wire signed [width+1:0] x1 = (tc && dplx) ? $signed(al) : $signed({1'b0, al});
  wire signed [width+1:0] y1 = (tc && dplx) ? $signed(bl) : $signed({1'b0, bl});
  // part 2: the high part in duplex mode, the whole word otherwise
  wire signed [width+1:0] xh = tc ? $signed(ah) : $signed({1'b0, ah});
  wire signed [width+1:0] yh = tc ? $signed(bh) : $signed({1'b0, bh});
  wire signed [width+1:0] xf = tc ? $signed(a) : $signed({1'b0, a});
  wire signed [width+1:0] yf = tc ? $signed(b) : $signed({1'b0, b});
  wire signed [width+1:0] x2 = dplx ? xh : xf;
  wire signed [width+1:0] y2 = dplx ? yh : yf;
  assign ok = (lt1 == (x1 < y1)) && (eq1 == (x1 == y1)) && (gt1 == (x1 > y1)) &&
              (lt2 == (x2 < y2)) && (eq2 == (x2 == y2)) && (gt2 == (x2 > y2));
endmodule

module DW_mult_dx_chk #(parameter width = 16, parameter p1_width = 8) (
  input [width-1:0] a, b, input tc, dplx, output ok);
  wire [2*width-1:0] product;
  DW_mult_dx #(width, p1_width) dut (.a(a), .b(b), .tc(tc), .dplx(dplx), .product(product));
  localparam integer P2 = width - p1_width;
  wire [p1_width-1:0] al = a[p1_width-1:0], bl = b[p1_width-1:0];
  wire [P2-1:0]       ah = a[width-1:p1_width], bh = b[width-1:p1_width];
  wire signed [2*width+1:0] xf = tc ? $signed(a)  : $signed({1'b0, a});
  wire signed [2*width+1:0] yf = tc ? $signed(b)  : $signed({1'b0, b});
  wire signed [2*width+1:0] xl = tc ? $signed(al) : $signed({1'b0, al});
  wire signed [2*width+1:0] yl = tc ? $signed(bl) : $signed({1'b0, bl});
  wire signed [2*width+1:0] xh = tc ? $signed(ah) : $signed({1'b0, ah});
  wire signed [2*width+1:0] yh = tc ? $signed(bh) : $signed({1'b0, bh});
  wire signed [2*width+1:0] pf = xf * yf, pl = xl * yl, ph = xh * yh;
  wire [2*width-1:0] e = dplx ? {ph[2*P2-1:0], pl[2*p1_width-1:0]} : pf[2*width-1:0];
  assign ok = (product == e);
endmodule

// ---------------------------------------------------------------- shifters
// Reference: move the word one position at a time, |shift| times.

module DW_shifter_chk #(parameter data_width = 8, parameter sh_width = 3,
                        parameter inv_mode = 0) (
  input [data_width-1:0] data_in, input data_tc, input [sh_width-1:0] sh,
  input sh_tc, sh_mode, output ok);
  wire [data_width-1:0] data_out;
  DW_shifter #(data_width, sh_width, inv_mode) dut (.data_in(data_in), .data_tc(data_tc),
    .sh(sh), .sh_tc(sh_tc), .sh_mode(sh_mode), .data_out(data_out));
  localparam integer W = data_width;
  reg [W-1:0] e;
  reg pad, right;
  integer k, n;
  always @* begin
    pad   = (inv_mode == 1) || (inv_mode == 3);
    e     = (inv_mode >= 2) ? ~data_in : data_in;
    right = sh_tc && sh[sh_width-1];
    n     = right ? ((1 << sh_width) - sh) : sh;
    for (k = 0; k < (1 << sh_width); k = k + 1)
      if (k < n) begin
        if (!sh_mode)   e = right ? {e[0], e[W-1:1]} : {e[W-2:0], e[W-1]};
        else if (right) e = {(data_tc ? e[W-1] : pad), e[W-1:1]};
        else            e = {e[W-2:0], pad};
      end
  end
  assign ok = (data_out == e);
endmodule

module DW_sla_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW_sla #(A_width, SH_width) dut (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e; reg right; integer k, n;
  always @* begin
    right = SH_TC && SH[SH_width-1];
    n = right ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n) e = right ? {e[A_width-1], e[A_width-1:1]} : (e << 1);
  end
  assign ok = (B == e);
endmodule

module DW_sra_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW_sra #(A_width, SH_width) dut (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e; reg left; integer k, n;
  always @* begin
    left = SH_TC && SH[SH_width-1];
    n = left ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n) e = left ? (e << 1) : {e[A_width-1], e[A_width-1:1]};
  end
  assign ok = (B == e);
endmodule

module DW_lbsh_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW_lbsh #(A_width, SH_width) dut (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e; reg right; integer k, n;
  always @* begin
    right = SH_TC && SH[SH_width-1];
    n = right ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n) e = right ? {e[0], e[A_width-1:1]} : {e[A_width-2:0], e[A_width-1]};
  end
  assign ok = (B == e);
endmodule

module DW_rbsh_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW_rbsh #(A_width, SH_width) dut (.A(A), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e; reg left; integer k, n;
  always @* begin
    left = SH_TC && SH[SH_width-1];
    n = left ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n) e = left ? {e[A_width-2:0], e[A_width-1]} : {e[0], e[A_width-1:1]};
  end
  assign ok = (B == e);
endmodule

module CW_lshiftl_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, output ok);
  wire [wA-1:0] Z;
  CW_lshiftl #(wA, wSH) dut (.A(A), .SH(SH), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1) if (k < SH) e = {e[wA-2:0], 1'b0};
  end
  assign ok = (Z == e);
endmodule

module CW_lshiftr_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, output ok);
  wire [wA-1:0] Z;
  CW_lshiftr #(wA, wSH) dut (.A(A), .SH(SH), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1) if (k < SH) e = {1'b0, e[wA-1:1]};
  end
  assign ok = (Z == e);
endmodule

module CW_ashiftr_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, output ok);
  wire [wA-1:0] Z;
  CW_ashiftr #(wA, wSH) dut (.A(A), .SH(SH), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1) if (k < SH) e = {e[wA-1], e[wA-1:1]};
  end
  assign ok = (Z == e);
endmodule

module CW_rotatel_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, output ok);
  wire [wA-1:0] Z;
  CW_rotatel #(wA, wSH) dut (.A(A), .SH(SH), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1) if (k < SH) e = {e[wA-2:0], e[wA-1]};
  end
  assign ok = (Z == e);
endmodule

module CW_rotater_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, output ok);
  wire [wA-1:0] Z;
  CW_rotater #(wA, wSH) dut (.A(A), .SH(SH), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1) if (k < SH) e = {e[0], e[wA-1:1]};
  end
  assign ok = (Z == e);
endmodule

module CW_shiftdir_chk #(parameter wA = 2, parameter wSH = 1) (
  input [wA-1:0] A, input [wSH-1:0] SH, input LEFT, TC, output ok);
  wire [wA-1:0] Z;
  CW_shiftdir #(wA, wSH) dut (.A(A), .SH(SH), .LEFT(LEFT), .TC(TC), .Z(Z));
  reg [wA-1:0] e; integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << wSH); k = k + 1)
      if (k < SH) e = LEFT ? {e[wA-2:0], 1'b0} : {TC & e[wA-1], e[wA-1:1]};
  end
  assign ok = (Z == e);
endmodule

// ------------------------------------------------- leading digits, encoders

module DW_lod_chk #(parameter a_width = 8) (input [a_width-1:0] a, output ok);
  localparam integer EW = $clog2(a_width) + 1;
  wire [a_width-1:0] dec; wire [EW-1:0] enc;
  DW_lod #(a_width) dut (.a(a), .dec(dec), .enc(enc));
  // MSB-first scan: count ones until the first zero
  integer i, n; reg run;
  always @* begin
    n = 0; run = 1;
    for (i = a_width - 1; i >= 0; i = i - 1)
      if (run && a[i]) n = n + 1; else run = 0;
  end
  wire all1 = (n == a_width);
  wire [a_width-1:0] e_dec = all1 ? 0 : ({{(a_width-1){1'b0}}, 1'b1} << (a_width - 1 - n));
  wire [EW-1:0]      e_enc = all1 ? {EW{1'b1}} : n;
  assign ok = (dec == e_dec) && (enc == e_enc);
endmodule

module DW_lsd_chk #(parameter a_width = 8) (input [a_width-1:0] a, output ok);
  localparam integer EW = (a_width > 1) ? $clog2(a_width) : 1;
  wire [EW-1:0] enc; wire [a_width-1:0] dec;
  DW_lsd #(a_width) dut (.a(a), .enc(enc), .dec(dec));
  // run length of the sign bit, MSB first
  integer i, n; reg run;
  always @* begin
    n = 0; run = 1;
    for (i = a_width - 1; i >= 0; i = i - 1)
      if (run && a[i] == a[a_width-1]) n = n + 1; else run = 0;
  end
  wire [EW-1:0]      e_enc = n - 1;
  wire [a_width-1:0] e_dec = {{(a_width-1){1'b0}}, 1'b1} << (a_width - n);
  assign ok = (enc == e_enc) && (dec == e_dec);
endmodule

module DW_lza_chk #(parameter width = 7) (input [width-1:0] a, b, output ok);
  localparam integer CW = $clog2(width);
  wire [CW-1:0] count;
  DW_lza #(width) dut (.a(a), .b(b), .count(count));
  wire [width-1:0] d = (a >= b) ? a - b : b - a;
  integer i, n; reg run;
  always @* begin
    n = 0; run = 1;
    for (i = width - 1; i >= 0; i = i - 1)
      if (run && !d[i]) n = n + 1; else run = 0;
  end
  wire [CW-1:0] e = (n > width - 1) ? width - 1 : n;
  assign ok = (count == e);
endmodule

module DW_pricod_chk #(parameter a_width = 8) (input [a_width-1:0] a, output ok);
  wire [a_width-1:0] cod; wire zero;
  DW_pricod #(a_width) dut (.a(a), .cod(cod), .zero(zero));
  // property: cod is one-hot, marks a set bit of a, and no bit of a above it
  wire [a_width:0] c2 = {cod, 1'b0};           // 2 * cod
  wire onehot = (cod != 0) && ((cod & (cod - 1)) == 0);
  assign ok = (zero == (a == 0)) &&
              ((a == 0) ? (cod == 0) : (onehot && ((a & cod) == cod) && ({1'b0, a} < c2)));
endmodule

module DW01_binenc_chk #(parameter A_width = 8, parameter ADDR_width = 4) (
  input [A_width-1:0] A, output ok);
  wire [ADDR_width-1:0] ADDR;
  DW01_binenc #(A_width, ADDR_width) dut (.A(A), .ADDR(ADDR));
  // property: bit ADDR of A is set and every bit below it is clear
  wire [A_width-1:0] below = ({{(A_width-1){1'b0}}, 1'b1} << ADDR) - 1'b1;
  assign ok = (A == 0) ? (ADDR == {ADDR_width{1'b1}})
                       : ((ADDR < A_width) && A[ADDR] && ((A & below) == 0));
endmodule

module CW_binenc_chk #(parameter wA = 2, parameter wZ = 1) (input [wA-1:0] A, output ok);
  wire [wZ-1:0] Z; wire ERR;
  CW_binenc #(wA, wZ) dut (.A(A), .Z(Z), .ERR(ERR));
  wire [wA-1:0] below = ({{(wA-1){1'b0}}, 1'b1} << Z) - 1'b1;
  assign ok = (ERR == (A == 0)) &&
              ((A == 0) ? (Z == {wZ{1'b1}}) : ((Z < wA) && A[Z] && ((A & below) == 0)));
endmodule

module CW_lzcount_chk #(parameter wA = 2, parameter wZ = 1) (input [wA-1:0] A, output ok);
  wire [wZ-1:0] Z; wire All0;
  CW_lzcount #(wA, wZ) dut (.A(A), .Z(Z), .All0(All0));
  integer i, n; reg run;
  always @* begin
    n = 0; run = 1;
    for (i = wA - 1; i >= 0; i = i - 1)
      if (run && !A[i]) n = n + 1; else run = 0;
  end
  wire [31:0] nn = n;
  assign ok = (All0 == (A == 0)) && (Z == nn[wZ-1:0]);
endmodule

module DW_decode_en_chk #(parameter width = 3) (input en, input [width-1:0] a, output ok);
  wire [(1<<width)-1:0] b;
  DW_decode_en #(width) dut (.en(en), .a(a), .b(b));
  reg good; integer i;
  always @* begin
    good = 1;
    for (i = 0; i < (1 << width); i = i + 1) good = good & (b[i] == (en && a == i));
  end
  assign ok = good;
endmodule

// ------------------------------------------------------------ normalization

module DW_norm_chk #(parameter a_width = 8, parameter srch_wind = 8,
                     parameter exp_width = 4, parameter exp_ctr = 0) (
  input [a_width-1:0] a, input [exp_width-1:0] exp_offset, output ok);
  wire no_detect, ovfl; wire [a_width-1:0] b; wire [exp_width-1:0] exp_adj;
  DW_norm #(a_width, srch_wind, exp_width, exp_ctr) dut (.a(a), .exp_offset(exp_offset),
    .no_detect(no_detect), .ovfl(ovfl), .b(b), .exp_adj(exp_adj));
  // MSB-first scan of the window
  integer i, s, e; reg found;
  always @* begin
    found = 0; s = srch_wind - 1;
    for (i = 0; i < srch_wind; i = i + 1)
      if (!found && a[a_width-1-i]) begin found = 1; s = i; end
    e = exp_ctr ? exp_offset - s : exp_offset + s;
  end
  wire [a_width-1:0]   e_b = a << s;
  wire [31:0]          ev  = e;
  assign ok = (no_detect == !found) && (b == e_b) && (exp_adj == ev[exp_width-1:0]) &&
              (ovfl == (e < 0 || e >= (1 << exp_width)));
endmodule

module DW_norm_rnd_chk #(parameter a_width = 16, parameter srch_wind = 4,
                         parameter exp_width = 4, parameter b_width = 10,
                         parameter exp_ctr = 0) (
  input [a_width-1:0] a_mag, input [exp_width-1:0] pos_offset,
  input sticky_bit, a_sign, input [2:0] rnd_mode, output ok);
  wire pos_err, no_detect; wire [b_width-1:0] b; wire [exp_width-1:0] pos;
  DW_norm_rnd #(a_width, srch_wind, exp_width, b_width, exp_ctr) dut (.a_mag(a_mag),
    .pos_offset(pos_offset), .sticky_bit(sticky_bit), .a_sign(a_sign), .rnd_mode(rnd_mode),
    .pos_err(pos_err), .no_detect(no_detect), .b(b), .pos(pos));
  localparam integer F = a_width - b_width;          // dropped fraction bits
  integer i, s, e; reg found;
  always @* begin
    found = 0; s = srch_wind - 1;
    for (i = 0; i < srch_wind; i = i + 1)
      if (!found && a_mag[a_width-1-i]) begin found = 1; s = i; end
  end
  wire [a_width-1:0] n = a_mag << s;
  wire [b_width:0]   m = n >> F;
  // the dropped fraction, compared with one half (sticky_bit lies below it)
  wire [a_width:0] fr   = (F == 0) ? 0 : (n - (m << F));
  wire [a_width:0] half = (F == 0) ? 0 : (1 << (F - 1));
  wire above = (F != 0) && ((fr > half) || (fr == half && sticky_bit));
  wire tie   = (F != 0) && (fr == half) && !sticky_bit;
  wire inexact = (fr != 0) || sticky_bit;
  reg up;
  always @*
    case (rnd_mode)
      1: up = 0;
      2: up = !a_sign && inexact;
      3: up = a_sign && inexact;
      4: up = above || tie;
      5: up = inexact;
      default: up = above || (tie && m[0]);
    endcase
  wire [b_width:0] mr = m + up;
  wire c = (mr == (1 << b_width));
  wire [b_width-1:0] e_b = c ? (1 << (b_width - 1)) : mr[b_width-1:0];
  always @* e = exp_ctr ? pos_offset - s + c : pos_offset + s - c;
  wire [31:0] ev = e;
  assign ok = (no_detect == !found) && (b == e_b) && (pos == ev[exp_width-1:0]) &&
              (pos_err == (e < 0 || e >= (1 << exp_width)));
endmodule

// ---------------------------------------------- ChipWare-only arithmetic
module CW_multadd_chk #(parameter wA = 8, parameter wB = 8, parameter wC = 16,
                        parameter wZ = 16) (
  input [wA-1:0] A, input [wB-1:0] B, input [wC-1:0] C, input TC, output ok);
  wire [wZ-1:0] Z;
  CW_multadd #(wA, wB, wC, wZ) dut (.A(A), .B(B), .C(C), .TC(TC), .Z(Z));
  localparam integer W = wA + wB + wC + wZ + 2;
  wire signed [W-1:0] x = TC ? $signed(A) : $signed({1'b0, A});
  wire signed [W-1:0] y = TC ? $signed(B) : $signed({1'b0, B});
  wire signed [W-1:0] c = TC ? $signed(C) : $signed({1'b0, C});
  wire signed [W-1:0] e = x * y + c;
  assign ok = (Z == e[wZ-1:0]);
endmodule

// 64-bit integer model: exact quotient (Verilog / truncates toward zero),
// then clamped to the q_width range.
module CW_div_sat_chk #(parameter a_width = 8, parameter b_width = 8, parameter q_width = 8,
                        parameter tc_mode = 0, parameter rem_mode = 1) (
  input [a_width-1:0] a, input [b_width-1:0] b, output ok);
  wire [q_width-1:0] quotient; wire [b_width-1:0] remainder; wire divide_by_0, saturation;
  CW_div_sat #(a_width, b_width, q_width, tc_mode, rem_mode) dut (
    .a(a), .b(b), .quotient(quotient), .remainder(remainder),
    .divide_by_0(divide_by_0), .saturation(saturation));
  reg signed [63:0] sa, sb, q, r, m, qmax, qmin, eq;
  reg [b_width-1:0] er; reg es;
  always @* begin
    sa = tc_mode ? $signed(a) : $signed({1'b0, a});
    sb = tc_mode ? $signed(b) : $signed({1'b0, b});
    qmax = tc_mode ? (64'sd1 <<< (q_width - 1)) - 1 : (64'sd1 <<< q_width) - 1;
    qmin = tc_mode ? -(64'sd1 <<< (q_width - 1)) : 0;
    es = 0;
    if (sb == 0) begin
      eq = (sa < 0) ? qmin : qmax;
      er = sa[b_width-1:0];
    end else begin
      q = sa / sb;
      r = sa % sb;
      m = (r != 0 && ((r < 0) != (sb < 0))) ? r + sb : r;
      es = (q > qmax) || (q < qmin);
      eq = (q > qmax) ? qmax : (q < qmin) ? qmin : q;
      er = rem_mode ? r[b_width-1:0] : m[b_width-1:0];
    end
  end
  assign ok = (divide_by_0 == (b == 0)) && (saturation == es) &&
              (quotient == eq[q_width-1:0]) && (remainder == er);
endmodule
