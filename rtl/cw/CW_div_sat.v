// CW_div_sat -- integer divider with a saturated quotient, ChipWare
// interface (no DesignWare equivalent).
//   The exact quotient of a / b (rounded toward zero; two's complement
//   when tc_mode = 1) is clamped to q_width bits: unsigned to
//   [0, 2^q_width - 1], signed to [-2^(q_width-1), 2^(q_width-1) - 1];
//   saturation = 1 when it was clamped. The exact quotient includes the
//   one case a fixed-width divider wraps: a = -2^(a_width-1), b = -1.
//   remainder: as DW_div (rem_mode = 1 remainder with a's sign, 0 modulus
//   with b's sign).
//   b = 0: divide_by_0 = 1, saturation = 0, quotient = the largest value
//   (signed: largest with a's sign, most negative when a < 0), remainder =
//   the low bits of a (as DW_div).
module CW_div_sat #(parameter a_width = 8, parameter b_width = 8, parameter q_width = 8,
                    parameter tc_mode = 0, parameter rem_mode = 1) (
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output [q_width-1:0] quotient,
  output [b_width-1:0] remainder,
  output               divide_by_0,
  output               saturation
);
  localparam [0:0]   TC = (tc_mode != 0);
  localparam integer W  = ((a_width + 1 > q_width) ? a_width + 1 : q_width) + 1;

  wire [a_width-1:0] q;
  DW_div #(a_width, b_width, tc_mode, rem_mode) u_div (
    .a(a), .b(b), .quotient(q), .remainder(remainder), .divide_by_0(divide_by_0));

  // exact quotient at W bits (W > a_width, so -2^(a_width-1) / -1 fits)
  wire wrap = TC & a[a_width-1] & ~|a[a_width-2:0] & &b;
  wire [W-1:0] qx = wrap ? ({{(W-1){1'b0}}, 1'b1} << (a_width - 1))
                         : {{(W-a_width){TC & q[a_width-1]}}, q};
  // q_width-bit limits at W bits
  wire [W-1:0] qmax = TC ? ({{(W-1){1'b0}}, 1'b1} << (q_width - 1)) - 1'b1
                         : ({{(W-1){1'b0}}, 1'b1} << q_width) - 1'b1;
  wire [W-1:0] qmin = TC ? ~qmax : {W{1'b0}};
  wire neg  = TC & qx[W-1];
  wire hi   = neg ? 1'b0 : (qx > qmax);                      // above the top
  wire lo   = neg & ($signed(qx) < $signed(qmin));           // below the bottom
  assign saturation = ~divide_by_0 & (hi | lo);
  wire [W-1:0] qs = hi ? qmax : (lo ? qmin : qx);
  // b = 0: the extreme in a's direction
  wire a_neg = TC & a[a_width-1];
  wire [W-1:0] qz = a_neg ? qmin : qmax;
  wire [W-1:0] qo = divide_by_0 ? qz : qs;
  assign quotient = qo[q_width-1:0];
endmodule
