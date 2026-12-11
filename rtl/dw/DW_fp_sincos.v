// DW_fp_sincos -- IEEE 754 sine / cosine.
// Interface: Synopsys public template DW_fp_sincos_inst.v (parameters
// sig_width, exp_width, ieee_compliance, pi_multiple, arch, err_range;
// ports a, sin_cos, z, status).
//   sin_cos = 0: sine, 1: cosine.
//   pi_multiple = 1: z = sin/cos(pi * a);  pi_multiple = 0: z = sin/cos(a).
// Accuracy contract (library-defined, see doc/families/fp.md): z is
// faithfully rounded -- one of the two floating-point neighbours of the
// exact result, and exactly it when representable.
//   Exact results: pi_multiple = 1, 2a an integer (0 or +-1);
//   pi_multiple = 0, a = +-0 only. Exact zeros: sin(pi*n) and sin(+-0) =
//   0 with the sign of a (sine is odd); cos(pi*(n+1/2)) = +0.
//   Specials: NaN -> canonical qNaN (invalid for an sNaN); +-inf -> qNaN
//   with invalid; cos(+-0) = 1.
//   status: inexact = the result is not exact; tiny = z subnormal (sine of
//   a tiny a); zero = z is +-0; huge and infinity never.
//   ieee_compliance, arch and err_range are accepted and ignored.
//   sig_width <= 58 (96-entry CORDIC table); pi_multiple = 0 also needs
//   exp_width <= 11 (1280 bits of 1/pi).
// Architecture.
//   1. Reduction to r = |a|/pi mod 2 (half turns), FRX fraction bits.
//      pi_multiple = 1: |a| mod 2, exact with FRX = T + sig_width + 1
//      whenever |a| >= 2^-T, T = ceil((P+5)/2).
//      pi_multiple = 0: mantissa x a window of L = P + FRX + 3 bits of 1/pi
//      chosen by the exponent (Payne-Hanek), FRX = 2P + 18; error below
//      2^-(FRX-1). The reduced angle can come close to a multiple of pi/2:
//      a continued-fraction bound gives dist(2a/pi, Z) >= 2^-(P+10) for
//      fp(2,3), fp(3,4), fp16, bfloat16, fp32 and fp64 (worst 2^-61.54 at
//      fp64, E = 797), so w below keeps P+5 correct bits. Other formats
//      are not covered by that bound.
//   2. Fold: r = n + t, n the nearest integer, so sin(pi r) = (-1)^n
//      sin(pi t) and cos(pi r) = (-1)^n sin(pi(1/2 - |t|)): z = +-sin(pi w),
//      w in [0, 1/2].
//   3. sin(pi w): w < 2^-T -> pi w (1 - eps), eps < 2^-(P+4), a
//      (P+4) x (P+7)-bit product; a tiny sine argument (|a| below 2^-T,
//      or 2^-Ts for radians, where sin a = a(1 - eps)) uses a itself;
//      otherwise a quarter-turn CORDIC (as DW_sincos), N = T + P + 4
//      steps, absolute error < 2^-(T+P+2), relative < 2^-(P+3).
//   4. A sticky 1 marks the value inexact; cip_fp_rnd rounds it to
//      nearest-even.
//   Step 3 for sig_width <= 23: a table indexed by w and a degree-2 polynomial
//   (cip_fx_sinpi, sin(pi w) = w g(w)) in place of the CORDIC.
//   The datapath is cip_fp_sincos at stages = 1 (combinational); that
//   helper also has a pipelined form (its header).
module DW_fp_sincos #(parameter sig_width = 23, parameter exp_width = 8,
                      parameter ieee_compliance = 0, parameter pi_multiple = 1,
                      parameter arch = 0, parameter err_range = 1) (
  input  [sig_width+exp_width:0] a,
  input                          sin_cos,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  cip_fp_sincos #(.sig_width(sig_width), .exp_width(exp_width), .pi_multiple(pi_multiple), .stages(1)) u_core (
    .clk(1'b0), .en(1'b1), .a(a), .sin_cos(sin_cos), .z(z), .status(status));
endmodule
