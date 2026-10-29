// DW_addsub_dx -- duplex adder/subtractor with saturation and averaging.
//   dplx = 0 (simplex): one width-bit operation with carry-in ci1;
//     co2 = its carry/borrow out, co1 = 0.
//   dplx = 1 (duplex): part 1 = bits [p1_width-1:0] with ci1 -> co1,
//     part 2 = bits [width-1:p1_width] with ci2 -> co2, independent.
//   Per part (library-defined where the public material is silent):
//     addsub = 0: a + b + ci;  addsub = 1: a - b - ci (ci is a borrow-in,
//       as for DW01_addsub);
//     tc = 1: operands are two's complement, 0: unsigned;
//     avg = 1: the exact result is halved, rounding toward minus infinity;
//     sat = 1: a result outside the part's range clamps to its max/min
//       (unsigned: all ones / 0; two's complement: 01..1 / 10..0),
//       sat = 0 wraps;
//     co is the raw carry (add) or borrow (subtract) of the unsigned part
//       operation, unaffected by tc, sat and avg.
module DW_addsub_dx #(parameter width = 24, parameter p1_width = 8) (
  input  [width-1:0] a,
  input  [width-1:0] b,
  input              ci1,
  input              ci2,
  input              addsub,
  input              tc,
  input              sat,
  input              avg,
  input              dplx,
  output [width-1:0] sum,
  output             co1,
  output             co2
);
  localparam integer P1 = p1_width;
  localparam integer P2 = width - p1_width;
  wire [width-1:0] s_f;
  wire [P1-1:0]    s_l;
  wire [P2-1:0]    s_h;
  wire co_f, co_l, co_h;
  cip_addsub_lane #(width) u_full (.x(a), .y(b), .ci(ci1), .sub(addsub), .tc(tc),
                                   .sat(sat), .avg(avg), .s(s_f), .co(co_f));
  cip_addsub_lane #(P1) u_lo (.x(a[P1-1:0]), .y(b[P1-1:0]), .ci(ci1), .sub(addsub), .tc(tc),
                              .sat(sat), .avg(avg), .s(s_l), .co(co_l));
  cip_addsub_lane #(P2) u_hi (.x(a[width-1:P1]), .y(b[width-1:P1]), .ci(ci2), .sub(addsub), .tc(tc),
                              .sat(sat), .avg(avg), .s(s_h), .co(co_h));
  assign sum = dplx ? {s_h, s_l} : s_f;
  assign co1 = dplx & co_l;
  assign co2 = dplx ? co_h : co_f;
endmodule
