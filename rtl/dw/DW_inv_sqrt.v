// DW_inv_sqrt -- fixed-point reciprocal square root: b = 1/sqrt(a).
// Interface: Synopsys public template DW_inv_sqrt_inst.v / _inst.vhd
// (parameter a_width; ports a, b, t). prec_control (second parameter) is
// from the public chisel-interface binding (DW_inv_sqrt.scala, legal range
// 0 .. (a_width-2)/2); templates that pass only a_width are unaffected.
// Format and contract (library-defined, doc/families/fxp.md):
//   a: a_width-bit fraction, x = a / 2^a_width; the normalized range is
//      [1/4, 1) (one of the two MSBs set).
//   b: 1/sqrt(x) with one integer bit, b / 2^(a_width-1), truncated: the
//      largest a_width-bit b with b^2 * a <= 2^(3*a_width-2), i.e.
//      b = min(floor(2^(a_width-1) / sqrt(x)), 2^a_width - 1). Exact
//      truncation, so |b - exact| < 1 ulp, b <= exact. For x = 1/4 (exact
//      2.0) and below, b saturates to all ones; a = 0 gives all ones.
//   t: 1 when a is below the normalized range (x < 1/4, a[W-1:W-2] = 0),
//      i.e. b is saturated because 1/sqrt(x) > 2.
// prec_control: accepted and ignored (always the full-precision result).
//
// Bit-serial: for k = W-1..0, set b[k] if (b + 2^k)^2 a <= C, tracked with
// the remainder R = C - b^2 a and P = b a: (b + 2^k)^2 a - b^2 a =
// P 2^(k+1) + a 2^(2k).
module DW_inv_sqrt #(parameter a_width = 8, parameter prec_control = 0) (
  input  [a_width-1:0] a,
  output [a_width-1:0] b,
  output               t
);
  localparam integer W  = a_width;
  localparam integer RW = 3 * W + 1;

  wire [RW-1:0] A = {{(RW-W){1'b0}}, a};
  wire [RW-1:0] R [0:W];
  wire [RW-1:0] P [0:W];
  assign R[0] = {2'b00, 1'b1, {(3*W-2){1'b0}}};       // C = 2^(3W-2)
  assign P[0] = {RW{1'b0}};
  genvar j;
  generate
    for (j = 0; j < W; j = j + 1) begin : g_bit
      localparam integer K = W - 1 - j;
      wire [RW-1:0] D  = (P[j] << (K + 1)) + (A << (2 * K));
      wire [RW:0]   df = {1'b0, R[j]} - {1'b0, D};
      wire          ge = ~df[RW];
      assign R[j+1] = ge ? df[RW-1:0] : R[j];
      assign P[j+1] = ge ? (P[j] + (A << K)) : P[j];
      assign b[K]   = ge;
    end
  endgenerate
  assign t = ~(a[W-1] | a[W-2]);
endmodule
