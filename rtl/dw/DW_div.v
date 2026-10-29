// DW_div -- combinational divider.
//   tc_mode  = 0: unsigned; 1: two's complement, quotient rounds toward 0.
//   rem_mode = 1: remainder takes a's sign (Verilog `%`);
//              0: modulus, takes b's sign (a == quotient*b + modulus is
//                 then not guaranteed; modulus = a mod b, floor sense).
//   divide_by_0 = (b == 0). Outputs on divide by zero are not public; this
//   implementation returns quotient = all ones (unsigned) or the
//   saturated value of a's sign (signed), and remainder = a's low bits.
// Architecture: restoring array, one subtract-and-select row per
// quotient bit, so no divide operator reaches the synthesis flow.
module DW_div #(parameter a_width = 8, parameter b_width = 8,
                parameter tc_mode = 0, parameter rem_mode = 1) (
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output [a_width-1:0] quotient,
  output [b_width-1:0] remainder,
  output               divide_by_0
);
  wire a_neg = (tc_mode != 0) & a[a_width-1];
  wire b_neg = (tc_mode != 0) & b[b_width-1];
  wire [a_width-1:0] ua = a_neg ? (~a + 1'b1) : a;
  wire [b_width-1:0] ub = b_neg ? (~b + 1'b1) : b;

  // Unsigned restoring division of ua by ub.
  wire [b_width:0]   r [0:a_width];       // partial remainder, < ub
  wire [a_width-1:0] uq;
  assign r[0] = {(b_width+1){1'b0}};
  genvar i;
  generate
    for (i = 0; i < a_width; i = i + 1) begin : g_row
      // shift in the next dividend bit (MSB first)
      wire [b_width+1:0] t = {r[i], ua[a_width-1-i]};
      wire [b_width+1:0] d = t - {1'b0, 1'b0, ub};
      assign uq[a_width-1-i] = ~d[b_width+1];
      // t < 2*ub, so the kept value always fits b_width+1 bits
      wire [b_width+1:0] nr = d[b_width+1] ? t : d;
      assign r[i+1] = nr[b_width:0];
    end
  endgenerate
  wire [b_width-1:0] ur = r[a_width][b_width-1:0];

  wire q_neg = a_neg ^ b_neg;
  wire [a_width-1:0] q_s = q_neg ? (~uq + 1'b1) : uq;
  wire [b_width-1:0] rem_s = a_neg ? (~ur + 1'b1) : ur;   // sign of a
  // modulus: when the remainder is nonzero and the signs differ, add b
  wire [b_width-1:0] mod_s = ((ur != 0) && (a_neg != b_neg)) ? (rem_s + b) : rem_s;

  assign divide_by_0 = (b == {b_width{1'b0}});
  wire [a_width-1:0] q_dz = (tc_mode == 0) ? {a_width{1'b1}}
                          : (a_neg ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}});
  assign quotient  = divide_by_0 ? q_dz : q_s;
  wire [a_width+b_width-1:0] a_ext = {{b_width{a_neg}}, a};
  assign remainder = divide_by_0 ? a_ext[b_width-1:0] : ((rem_mode != 0) ? rem_s : mod_s);
endmodule
