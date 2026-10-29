// DW01_satrnd -- arithmetic saturation and rounding.
//   Selects the field din[msb_out:lsb_out].
//   rnd = 1: rounds half up, adding din[lsb_out-1] (no effect when lsb_out == 0).
//   ov  = 1 when the (rounded) value is outside the field's range: signed
//         when tc = 1, unsigned when tc = 0.
//   sat = 1: an out-of-range result clamps to the field's max/min;
//   sat = 0: the result wraps (truncates).
// Rounding/overflow details are not public; see doc/compatibility.md.
module DW01_satrnd #(parameter width = 16, parameter msb_out = 15,
                     parameter lsb_out = 0) (
  input  [width-1:0]           din,
  input                        tc,
  input                        sat,
  input                        rnd,
  output                       ov,
  output [msb_out-lsb_out:0]   dout
);
  localparam integer N  = msb_out - lsb_out + 1;   // output field width
  localparam integer W  = width - lsb_out + 1;     // shifted width + 1 carry bit
  wire          sgn  = tc & din[width-1];
  wire [W-1:0]  shf  = {sgn, din[width-1:lsb_out]};
  wire          rbit = (lsb_out > 0) ? (rnd & din[(lsb_out > 0) ? lsb_out-1 : 0]) : 1'b0;
  wire [W-1:0]  r    = shf + {{(W-1){1'b0}}, rbit};
  // r is a W-bit two's complement (tc) / unsigned (~tc) value; the
  // carry-in from rounding can only push it upward.
  wire [W-1:0]  top_ones  = {W{1'b1}} << (N - 1);   // bits [W-1:N-1]
  wire [W-1:0]  top_unsgn = {W{1'b1}} << N;         // bits [W-1:N]
  wire fits_s = ((r & top_ones) == 0) || ((r & top_ones) == top_ones);
  wire fits_u = ((r & top_unsgn) == 0);
  // In unsigned mode the extra carry bit makes r non-negative always.
  assign ov = tc ? ~fits_s : ~fits_u;
  wire neg = tc & r[W-1];
  wire [N-1:0] maxv = tc ? {1'b0, {(N-1){1'b1}}} : {N{1'b1}};
  wire [N-1:0] minv = tc ? {1'b1, {(N-1){1'b0}}} : {N{1'b0}};
  assign dout = (sat & ov) ? (neg ? minv : maxv) : r[N-1:0];
endmodule
