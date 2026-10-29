// cip_fx_logc -- fixed-point logarithm of a normalized input (internal
// helper of DW_log2 and DW_ln; doc/families/fxp.md).
// a: op_width bits, read as 1.a[n-2:0] in [1, 2) (the MSB is not read).
// z = log(1.a) as an n-bit fraction (z / 2^n), log = log2 (KIND 0) or ln
// (KIND 1), rounded to nearest from an approximation with error below
// 2^-(n+1): |z - log(1.a) * 2^n| < 1, and z = 0 exactly for 1.a = 1.
//
// Multiplicative normalization: for i = 1..N, if x * (1 + 2^-i) < 2, take
// the factor and add K(i) = log(1 + 2^-i) to acc. Then x * prod ~ 2 and
// log(1.a) = log(2) - acc. N = n + 3, Q = n + 4 + clog2(N+1) fraction bits.
module cip_fx_logc #(parameter n = 8, parameter KIND = 0) (
  input  [n-1:0] a,
  output [n-1:0] z
);
  localparam integer N = n + 3;
  localparam integer Q = n + 4 + $clog2(N + 1);

  wire [N*Q-1:0] c;
  wire [Q-1:0]   k;
  cip_fx_ctab #(.KIND(KIND), .N(N), .Q(Q)) u_tab (.c(c), .k(k));

  wire [Q:0]   x   [0:N];                      // 1 integer bit, Q fraction bits
  wire [Q+1:0] acc [0:N];
  assign x[0]   = {1'b1, a[n-2:0], {(Q-n+1){1'b0}}};
  assign acc[0] = {(Q+2){1'b0}};
  genvar i;
  generate
    for (i = 1; i <= N; i = i + 1) begin : g_st
      wire [Q+1:0] t  = {1'b0, x[i-1]} + {1'b0, (x[i-1] >> i)};
      wire         ok = ~t[Q+1];               // x * (1 + 2^-i) < 2
      assign x[i]   = ok ? t[Q:0] : x[i-1];
      assign acc[i] = ok ? (acc[i-1] + {2'b00, c[(i-1)*Q +: Q]}) : acc[i-1];
    end
  endgenerate

  wire [Q+1:0] one = (KIND == 0) ? {2'b01, {Q{1'b0}}} : {2'b00, k};
  wire [Q+1:0] v   = one - acc[N];             // log(1.a), may be slightly < 0 near 1
  wire         neg = v[Q+1];
  wire [n+1:0] zr  = {1'b0, v[Q:Q-n]} + {{(n+1){1'b0}}, v[Q-n-1]};
  wire         ov  = |zr[n+1:n];
  assign z = neg ? {n{1'b0}} : ov ? {n{1'b1}} : zr[n-1:0];
endmodule
