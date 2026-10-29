// DW_cmp_dx -- duplex comparator.
//   dplx = 1: part 1 compares a[p1_width-1:0] with b[p1_width-1:0]
//     (lt1/eq1/gt1), part 2 compares a[width-1:p1_width] with
//     b[width-1:p1_width] (lt2/eq2/gt2); both two's complement when tc = 1.
//   dplx = 0: lt2/eq2/gt2 compare the full width (two's complement when
//     tc = 1). lt1/eq1/gt1 still compare the low p1_width bits, as
//     unsigned numbers (in simplex mode they are not a signed quantity);
//     this is library-defined.
module DW_cmp_dx #(parameter width = 24, parameter p1_width = 16) (
  input  [width-1:0] a,
  input  [width-1:0] b,
  input              tc,
  input              dplx,
  output             lt1,
  output             eq1,
  output             gt1,
  output             lt2,
  output             eq2,
  output             gt2
);
  localparam integer P1 = p1_width;
  wire s1 = tc & dplx;
  wire signed [P1:0] la = {s1 & a[P1-1], a[P1-1:0]};
  wire signed [P1:0] lb = {s1 & b[P1-1], b[P1-1:0]};
  // part 2: the low part masked to zero in duplex mode leaves the order
  // of the high parts, and the sign bit is the same.
  wire [width-1:0] ma = dplx ? {a[width-1:P1], {P1{1'b0}}} : a;
  wire [width-1:0] mb = dplx ? {b[width-1:P1], {P1{1'b0}}} : b;
  wire signed [width:0] ha = {tc & ma[width-1], ma};
  wire signed [width:0] hb = {tc & mb[width-1], mb};
  assign lt1 = (la < lb);
  assign eq1 = (la == lb);
  assign gt1 = (la > lb);
  assign lt2 = (ha < hb);
  assign eq2 = (ha == hb);
  assign gt2 = (ha > hb);
endmodule
