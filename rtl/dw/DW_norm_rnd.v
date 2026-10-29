// DW_norm_rnd -- normalization and rounding.
// Entirely library-defined beyond the port list:
//   1. a_mag is normalized as in DW_norm: the leading 1 is searched in the
//      top srch_wind bits; shift s = its distance from the MSB, or
//      srch_wind - 1 with no_detect = 1 when there is none. n = a_mag << s.
//   2. b is the top b_width bits of n (2 <= b_width <= a_width), rounded.
//      guard = the next bit of n, sticky = OR of the bits below it and
//      sticky_bit.
//   3. rnd_mode: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward
//      -inf, 4 nearest with ties away from zero, 5 away from zero, 6 and 7
//      as 0. The direction of +/-inf uses a_sign (1 = negative).
//   4. If rounding carries out of b_width bits, b = 10...0 and the shift
//      counts one less: c = 1.
//   5. pos = pos_offset + s - c (exp_ctr = 0) or pos_offset - s + c
//      (exp_ctr = 1), mod 2^exp_width; pos_err = the exact value does not
//      fit exp_width unsigned bits.
module DW_norm_rnd #(parameter a_width = 16, parameter srch_wind = 4,
                     parameter exp_width = 4, parameter b_width = 10,
                     parameter exp_ctr = 0) (
  input  [a_width-1:0]   a_mag,
  input  [exp_width-1:0] pos_offset,
  input                  sticky_bit,
  input                  a_sign,
  input  [2:0]           rnd_mode,
  output                 pos_err,
  output                 no_detect,
  output [b_width-1:0]   b,
  output [exp_width-1:0] pos
);
  localparam integer SW = $clog2(srch_wind);          // srch_wind >= 2
  localparam integer XW = ((exp_width > SW) ? exp_width : SW) + 2;
  reg [SW-1:0] s;
  reg          nd;
  integer i;
  always @* begin
    s  = srch_wind - 1;
    nd = 1'b1;
    for (i = a_width - srch_wind; i < a_width; i = i + 1)
      if (a_mag[i]) begin
        s  = a_width - 1 - i;
        nd = 1'b0;
      end
  end
  assign no_detect = nd;
  wire [a_width-1:0] n = a_mag << s;
  wire [b_width-1:0] m = n[a_width-1 -: b_width];
  // n with one guard position and a sticky_bit position appended
  wire [a_width+1:0] nx = {n, 1'b0, sticky_bit};
  wire guard  = nx[a_width+1-b_width];
  wire sticky = |nx[a_width-b_width:0];
  reg inc;
  always @* begin
    case (rnd_mode)
      3'd1:    inc = 1'b0;
      3'd2:    inc = ~a_sign & (guard | sticky);
      3'd3:    inc =  a_sign & (guard | sticky);
      3'd4:    inc = guard;
      3'd5:    inc = guard | sticky;
      default: inc = guard & (sticky | m[0]);
    endcase
  end
  wire [b_width:0] mr = m + inc;
  wire             c  = mr[b_width];
  assign b = c ? {1'b1, {(b_width-1){1'b0}}} : mr[b_width-1:0];
  wire [XW-1:0] eo = pos_offset;
  wire [XW-1:0] sx = s;
  wire [XW-1:0] e  = (exp_ctr != 0) ? (eo - sx + c) : (eo + sx - c);
  assign pos     = e[exp_width-1:0];
  assign pos_err = |e[XW-1:exp_width];
endmodule
