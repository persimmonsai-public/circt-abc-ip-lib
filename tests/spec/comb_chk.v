// Specification checkers for the combinational blocks.
//
// Each <IP>_chk instantiates the block and recomputes what it must output,
// written independently of the implementation (plain operators, loops,
// or a defining property where the output is implementation defined, as
// for DW02_tree/DW02_multp/DW01_csa). `ok` is proven constant 1 by SAT
// over all inputs (spec_job in flow/job.py), or checked by random simulation for
// configurations too wide to prove.

module DW01_add_chk #(parameter width = 8) (
  input [width-1:0] A, B, input CI, output ok);
  wire [width-1:0] SUM; wire CO;
  DW01_add #(width) dut (.A(A), .B(B), .CI(CI), .SUM(SUM), .CO(CO));
  wire [width:0] exp = A + B + CI;
  assign ok = ({CO, SUM} == exp);
endmodule

module DW01_sub_chk #(parameter width = 8) (
  input [width-1:0] A, B, input CI, output ok);
  wire [width-1:0] DIFF; wire CO;
  DW01_sub #(width) dut (.A(A), .B(B), .CI(CI), .DIFF(DIFF), .CO(CO));
  wire [width:0] bci = B + CI;
  wire [width-1:0] d = A - B - CI;
  assign ok = (DIFF == d) && (CO == (A < bci));
endmodule

module DW01_addsub_chk #(parameter width = 8) (
  input [width-1:0] A, B, input CI, ADD_SUB, output ok);
  wire [width-1:0] SUM; wire CO;
  DW01_addsub #(width) dut (.A(A), .B(B), .CI(CI), .ADD_SUB(ADD_SUB), .SUM(SUM), .CO(CO));
  wire [width:0] add = A + B + CI;
  wire [width:0] bci = B + CI;
  wire [width-1:0] d = A - B - CI;
  assign ok = ADD_SUB ? ((SUM == d) && (CO == (A < bci))) : ({CO, SUM} == add);
endmodule

module DW01_inc_chk #(parameter width = 8) (input [width-1:0] A, output ok);
  wire [width-1:0] SUM;
  DW01_inc #(width) dut (.A(A), .SUM(SUM));
  wire [width-1:0] d = SUM - A;   // width bits: wrap-around must count
  assign ok = (d == 1);
endmodule

module DW01_dec_chk #(parameter width = 8) (input [width-1:0] A, output ok);
  wire [width-1:0] SUM;
  DW01_dec #(width) dut (.A(A), .SUM(SUM));
  wire [width-1:0] back = SUM + 1'b1;
  assign ok = (back == A);
endmodule

module DW01_incdec_chk #(parameter width = 8) (input [width-1:0] A, input INC_DEC, output ok);
  wire [width-1:0] SUM;
  DW01_incdec #(width) dut (.A(A), .INC_DEC(INC_DEC), .SUM(SUM));
  wire [width-1:0] inc = A + 1'b1, dec = A - 1'b1;
  assign ok = SUM == (INC_DEC ? dec : inc);
endmodule

module DW01_absval_chk #(parameter width = 8) (input [width-1:0] A, output ok);
  wire [width-1:0] ABSVAL;
  DW01_absval #(width) dut (.A(A), .ABSVAL(ABSVAL));
  wire [width-1:0] neg = 0 - A;
  assign ok = ABSVAL == ($signed(A) < 0 ? neg : A);
endmodule

module DW01_cmp2_chk #(parameter width = 8) (
  input [width-1:0] A, B, input LEQ, TC, output ok);
  wire LT_LE, GE_GT;
  DW01_cmp2 #(width) dut (.A(A), .B(B), .LEQ(LEQ), .TC(TC), .LT_LE(LT_LE), .GE_GT(GE_GT));
  // one extra bit carries the operand's sign (TC) or a zero (unsigned)
  wire signed [width:0] sa = {TC & A[width-1], A};
  wire signed [width:0] sb = {TC & B[width-1], B};
  assign ok = LEQ ? (LT_LE == (sa <= sb) && GE_GT == (sa > sb))
                  : (LT_LE == (sa <  sb) && GE_GT == (sa >= sb));
endmodule

module DW01_cmp6_chk #(parameter width = 8) (input [width-1:0] A, B, input TC, output ok);
  wire LT, GT, EQ, LE, GE, NE;
  DW01_cmp6 #(width) dut (.A(A), .B(B), .TC(TC), .LT(LT), .GT(GT), .EQ(EQ), .LE(LE), .GE(GE), .NE(NE));
  wire signed [width:0] sa = {TC & A[width-1], A};
  wire signed [width:0] sb = {TC & B[width-1], B};
  assign ok = (LT == (sa < sb)) && (GT == (sa > sb)) && (EQ == (sa == sb)) &&
              (LE == (sa <= sb)) && (GE == (sa >= sb)) && (NE == (sa != sb));
endmodule

module DW01_csa_chk #(parameter width = 8) (input [width-1:0] a, b, c, input ci, output ok);
  wire [width-1:0] carry, sum; wire co;
  DW01_csa #(width) dut (.a(a), .b(b), .c(c), .ci(ci), .carry(carry), .sum(sum), .co(co));
  wire [width+1:0] lhs = a + b + c + ci;
  wire [width+1:0] rhs = sum + carry + (co << width);
  assign ok = (lhs == rhs);
endmodule

module DW01_ash_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input DATA_TC, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW01_ash #(A_width, SH_width) dut (.A(A), .DATA_TC(DATA_TC), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e;
  integer k, n;
  always @* begin
    // |SH|; plain integer arithmetic (a signed negation inside a ternary
    // with an unsigned arm loses its sign)
    n = (SH_TC && SH[SH_width-1]) ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n)
        e = (SH_TC && SH[SH_width-1]) ? {DATA_TC & e[A_width-1], e[A_width-1:1]} : (e << 1);
  end
  assign ok = (B == e);
endmodule

module DW_rash_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input DATA_TC, input [SH_width-1:0] SH, input SH_TC, output ok);
  wire [A_width-1:0] B;
  DW_rash #(A_width, SH_width) dut (.A(A), .DATA_TC(DATA_TC), .SH(SH), .SH_TC(SH_TC), .B(B));
  reg [A_width-1:0] e;
  integer k, n;
  always @* begin
    // |SH|; plain integer arithmetic (a signed negation inside a ternary
    // with an unsigned arm loses its sign)
    n = (SH_TC && SH[SH_width-1]) ? ((1 << SH_width) - SH) : SH;
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < n)
        e = (SH_TC && SH[SH_width-1]) ? (e << 1) : {DATA_TC & e[A_width-1], e[A_width-1:1]};
  end
  assign ok = (B == e);
endmodule

module DW01_bsh_chk #(parameter A_width = 8, parameter SH_width = 3) (
  input [A_width-1:0] A, input [SH_width-1:0] SH, output ok);
  wire [A_width-1:0] B;
  DW01_bsh #(A_width, SH_width) dut (.A(A), .SH(SH), .B(B));
  reg [A_width-1:0] e;
  integer k;
  always @* begin
    e = A;
    for (k = 0; k < (1 << SH_width); k = k + 1)
      if (k < SH) e = {e[A_width-2:0], e[A_width-1]};
  end
  assign ok = (B == e);
endmodule

module DW01_decode_chk #(parameter width = 3) (input [width-1:0] A, output ok);
  wire [(1<<width)-1:0] B;
  DW01_decode #(width) dut (.A(A), .B(B));
  reg good; integer i;
  always @* begin
    good = 1'b1;
    for (i = 0; i < (1 << width); i = i + 1) good = good & (B[i] == (A == i));
  end
  assign ok = good;
endmodule

module DW01_mux_any_chk #(parameter A_width = 8, parameter SEL_width = 2,
                          parameter MUX_width = 2) (
  input [A_width-1:0] A, input [SEL_width-1:0] SEL, output ok);
  wire [MUX_width-1:0] MUX;
  DW01_mux_any #(A_width, SEL_width, MUX_width) dut (.A(A), .SEL(SEL), .MUX(MUX));
  reg [MUX_width-1:0] e; integer j, idx;
  always @* begin
    for (j = 0; j < MUX_width; j = j + 1) begin
      idx = SEL * MUX_width + j;
      e[j] = (idx < A_width) ? A[idx] : 1'b0;
    end
  end
  assign ok = (MUX == e);
endmodule

module DW01_prienc_chk #(parameter A_width = 8, parameter INDEX_width = 4) (
  input [A_width-1:0] A, output ok);
  wire [INDEX_width-1:0] INDEX;
  DW01_prienc #(A_width, INDEX_width) dut (.A(A), .INDEX(INDEX));
  reg [INDEX_width-1:0] e; reg found; integer i;
  always @* begin
    e = 0; found = 0;
    for (i = A_width - 1; i >= 0; i = i - 1)
      if (!found && A[i]) begin e = i + 1; found = 1; end
  end
  assign ok = (INDEX == e);
endmodule

module DW01_satrnd_chk #(parameter width = 16, parameter msb_out = 15,
                         parameter lsb_out = 0) (
  input [width-1:0] din, input tc, sat, rnd, output ok);
  localparam integer N = msb_out - lsb_out + 1;
  wire ov; wire [N-1:0] dout;
  DW01_satrnd #(width, msb_out, lsb_out) dut (.din(din), .tc(tc), .sat(sat), .rnd(rnd), .ov(ov), .dout(dout));
  // 64-bit integer model
  reg signed [63:0] v, lo, hi;
  reg e_ov; reg [N-1:0] e;
  always @* begin
    v  = tc ? $signed(din) : $signed({1'b0, din});
    v  = v >>> lsb_out;                           // floor
    if (rnd && lsb_out > 0) v = v + din[(lsb_out > 0) ? lsb_out - 1 : 0];
    lo = tc ? -(64'sd1 <<< (N - 1)) : 64'sd0;
    hi = tc ?  (64'sd1 <<< (N - 1)) - 1 : (64'sd1 <<< N) - 1;
    e_ov = (v < lo) || (v > hi);
    e  = (sat && e_ov) ? ((v < lo) ? lo[N-1:0] : hi[N-1:0]) : v[N-1:0];
  end
  assign ok = (ov == e_ov) && (dout == e);
endmodule

module DW02_mult_chk #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, output ok);
  wire [A_width+B_width-1:0] PRODUCT;
  DW02_mult #(A_width, B_width) dut (.A(A), .B(B), .TC(TC), .PRODUCT(PRODUCT));
  wire signed [A_width+B_width-1:0] sp = $signed(A) * $signed(B);
  wire [A_width+B_width-1:0] up = A * B;
  assign ok = PRODUCT == (TC ? sp : up);
endmodule

module DW02_mac_chk #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input [A_width+B_width-1:0] C,
  input TC, output ok);
  wire [A_width+B_width-1:0] MAC;
  DW02_mac #(A_width, B_width) dut (.A(A), .B(B), .C(C), .TC(TC), .MAC(MAC));
  wire signed [A_width+B_width-1:0] sp = $signed(A) * $signed(B);
  wire [A_width+B_width-1:0] up = A * B;
  assign ok = MAC == (TC ? sp : up) + C;
endmodule

module DW02_sum_chk #(parameter num_inputs = 4, parameter input_width = 8) (
  input [num_inputs*input_width-1:0] INPUT, output ok);
  wire [input_width-1:0] SUM;
  DW02_sum #(num_inputs, input_width) dut (.INPUT(INPUT), .SUM(SUM));
  reg [input_width-1:0] e; integer i;
  always @* begin
    e = 0;
    for (i = num_inputs - 1; i >= 0; i = i - 1) e = e + (INPUT >> (i * input_width));
  end
  assign ok = (SUM == e);
endmodule

module DW02_tree_chk #(parameter num_inputs = 4, parameter input_width = 8) (
  input [num_inputs*input_width-1:0] INPUT, output ok);
  wire [input_width-1:0] OUT0, OUT1;
  DW02_tree #(num_inputs, input_width) dut (.INPUT(INPUT), .OUT0(OUT0), .OUT1(OUT1));
  reg [input_width-1:0] e; integer i;
  always @* begin
    e = 0;
    for (i = 0; i < num_inputs; i = i + 1) e = e + INPUT[i*input_width +: input_width];
  end
  wire [input_width-1:0] got = OUT0 + OUT1;
  assign ok = (got == e);
endmodule

module DW02_multp_chk #(parameter a_width = 8, parameter b_width = 8,
                        parameter out_width = 18) (
  input [a_width-1:0] a, input [b_width-1:0] b, input tc, output ok);
  wire [out_width-1:0] out0, out1;
  DW02_multp #(a_width, b_width, out_width) dut (.a(a), .b(b), .tc(tc), .out0(out0), .out1(out1));
  wire signed [out_width-1:0] sp = $signed(a) * $signed(b);
  wire [out_width-1:0] up = a * b;
  wire [out_width-1:0] got = out0 + out1;
  assign ok = got == (tc ? sp : up);
endmodule

module DW_square_chk #(parameter width = 8) (input [width-1:0] a, input tc, output ok);
  wire [2*width-1:0] square;
  DW_square #(width) dut (.a(a), .tc(tc), .square(square));
  wire signed [2*width-1:0] sp = $signed(a) * $signed(a);
  wire [2*width-1:0] up = a * a;
  assign ok = square == (tc ? sp : up);
endmodule

module DW_div_chk #(parameter a_width = 8, parameter b_width = 8,
                    parameter tc_mode = 0, parameter rem_mode = 1) (
  input [a_width-1:0] a, input [b_width-1:0] b, output ok);
  wire [a_width-1:0] quotient; wire [b_width-1:0] remainder; wire divide_by_0;
  DW_div #(a_width, b_width, tc_mode, rem_mode) dut (
    .a(a), .b(b), .quotient(quotient), .remainder(remainder), .divide_by_0(divide_by_0));
  // 64-bit integer model; Verilog's signed / and % truncate toward zero.
  reg signed [63:0] sa, sb, q, r, m;
  reg [a_width-1:0] eq; reg [b_width-1:0] er;
  always @* begin
    sa = tc_mode ? $signed(a) : $signed({1'b0, a});
    sb = tc_mode ? $signed(b) : $signed({1'b0, b});
    if (sb == 0) begin
      eq = tc_mode ? (sa < 0 ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}})
                   : {a_width{1'b1}};
      er = sa[b_width-1:0];
    end else begin
      q = sa / sb;
      r = sa % sb;
      m = (r != 0 && ((r < 0) != (sb < 0))) ? r + sb : r;
      eq = q[a_width-1:0];
      er = rem_mode ? r[b_width-1:0] : m[b_width-1:0];
    end
  end
  assign ok = (divide_by_0 == (b == 0)) && (quotient == eq) && (remainder == er);
endmodule

module DW_sqrt_chk #(parameter width = 8, parameter tc_mode = 0) (
  input [width-1:0] a, output ok);
  localparam integer R = (width + 1) / 2;
  wire [R-1:0] root;
  DW_sqrt #(width, tc_mode) dut (.a(a), .root(root));
  wire [width-1:0] mag = (tc_mode && a[width-1]) ? (0 - a) : a;
  wire [2*R+1:0] lo = root * root;
  wire [2*R+1:0] hi = (root + 1) * (root + 1);
  assign ok = (lo <= mag) && (mag < hi);
endmodule

module DW_minmax_chk #(parameter width = 8, parameter num_inputs = 4) (
  input [num_inputs*width-1:0] a, input tc, min_max, output ok);
  localparam integer IW = (num_inputs > 1) ? $clog2(num_inputs) : 1;
  wire [width-1:0] value; wire [IW-1:0] index;
  DW_minmax #(width, num_inputs) dut (.a(a), .tc(tc), .min_max(min_max), .value(value), .index(index));
  // value is attained at index, no earlier word attains it, and it bounds
  // every word in the right direction.
  reg good; integer i;
  reg signed [width:0] v, x;
  always @* begin
    v = {tc & value[width-1], value};
    good = (index < num_inputs) && (a[index*width +: width] == value);
    for (i = 0; i < num_inputs; i = i + 1) begin
      x = {tc & a[i*width+width-1], a[i*width +: width]};
      good = good & (min_max ? (v >= x) : (v <= x));
      if (i < index) good = good & (a[i*width +: width] != value);
    end
  end
  assign ok = good;
endmodule

module DW_lzd_chk #(parameter a_width = 8) (input [a_width-1:0] a, output ok);
  localparam integer EW = $clog2(a_width) + 1;
  wire [a_width-1:0] dec; wire [EW-1:0] enc;
  DW_lzd #(a_width) dut (.a(a), .dec(dec), .enc(enc));
  reg [EW-1:0] n; reg [a_width-1:0] d; reg seen; integer i;
  always @* begin
    n = 0; d = 0; seen = 0;
    for (i = a_width - 1; i >= 0; i = i - 1) begin
      if (!seen && a[i]) begin seen = 1; d[i] = 1'b1; end
      if (!seen) n = n + 1;
    end
    if (!seen) n = {EW{1'b1}};
  end
  assign ok = (enc == n) && (dec == d);
endmodule

module DW_bin2gray_chk #(parameter width = 8) (input [width-1:0] b, output ok);
  wire [width-1:0] g;
  DW_bin2gray #(width) dut (.b(b), .g(g));
  reg [width-1:0] e; integer i;
  always @* begin
    for (i = 0; i < width; i = i + 1)
      e[i] = (i == width - 1) ? b[i] : (b[i] ^ b[(i + 1 < width) ? i + 1 : i]);
  end
  assign ok = (g == e);
endmodule

module DW_gray2bin_chk #(parameter width = 8) (input [width-1:0] g, output ok);
  wire [width-1:0] b;
  DW_gray2bin #(width) dut (.g(g), .b(b));
  // inverse property: converting the result back must give g
  wire [width-1:0] back = b ^ (b >> 1);
  assign ok = (back == g);
endmodule

module DW_inc_gray_chk #(parameter width = 8) (input [width-1:0] a, input ci, output ok);
  wire [width-1:0] z;
  DW_inc_gray #(width) dut (.a(a), .ci(ci), .z(z));
  // z and a decode to consecutive binary values (or equal ones when !ci)
  reg [width-1:0] ba, bz; integer i;
  always @* begin
    ba[width-1] = a[width-1]; bz[width-1] = z[width-1];
    for (i = width - 2; i >= 0; i = i - 1) begin
      ba[i] = ba[i+1] ^ a[i]; bz[i] = bz[i+1] ^ z[i];
    end
  end
  wire [width-1:0] nxt = ba + ci;
  assign ok = (bz == nxt);
endmodule

module DW_thermdec_chk #(parameter width = 3) (input en, input [width-1:0] a, output ok);
  wire [(1<<width)-1:0] b;
  DW_thermdec #(width) dut (.en(en), .a(a), .b(b));
  reg good; integer i;
  always @* begin
    good = 1'b1;
    for (i = 0; i < (1 << width); i = i + 1) good = good & (b[i] == (en && i <= a));
  end
  assign ok = good;
endmodule

module CW_sum_chk #(parameter nI = 2, parameter wAi = 8, parameter wZ = 8) (
  input [nI*wAi-1:0] A, input TC, output ok);
  wire [wZ-1:0] Z;
  CW_sum #(nI, wAi, wZ) dut (.A(A), .TC(TC), .Z(Z));
  reg signed [63:0] s; integer i;
  always @* begin
    s = 0;
    for (i = 0; i < nI; i = i + 1)
      s = s + (TC ? $signed(A[i*wAi +: wAi]) : $signed({1'b0, A[i*wAi +: wAi]}));
  end
  assign ok = (Z == s[wZ-1:0]);
endmodule
