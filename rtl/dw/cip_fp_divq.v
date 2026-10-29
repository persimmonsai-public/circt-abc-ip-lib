// cip_fp_divq -- significand quotient for DW_fp_div (internal helper of the
// DW_fp_* family): q = floor(x * 2^K / y) and st = (remainder != 0), for
// P-bit x, y with y's MSB set and x < 2y, so q < 2^(K+1).
// Architecture: restoring division, one subtract-and-select row per bit.
module cip_fp_divq #(parameter P = 24, parameter K = 26) (
  input  [P-1:0] x,
  input  [P-1:0] y,
  output [K:0]   q,
  output         st
);
  wire [P:0] r [0:K+1];          // partial remainders, each < y
  // first bit: x >= y ?
  wire [P:0] d0 = {1'b0, x} - {1'b0, y};
  assign q[K] = ~d0[P];
  assign r[0] = d0[P] ? {1'b0, x} : d0;
  genvar i;
  generate
    for (i = 0; i < K; i = i + 1) begin : g_row
      wire [P+1:0] t = {r[i], 1'b0};
      wire [P+1:0] d = t - {2'b00, y};
      assign q[K-1-i] = ~d[P+1];
      wire [P+1:0] nr = d[P+1] ? t : d;
      assign r[i+1] = nr[P:0];
    end
  endgenerate
  assign st = |r[K];
endmodule
