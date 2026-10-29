// cip_fp_exp2c -- 2^x for a signed fixed-point x, rounded to the IEEE format
// (internal helper of DW_fp_exp2 and DW_fp_exp).
//
// x = xs / 2^Q (two's complement, XW bits). x = I + f with I = floor(x),
// f in [0, 1). 2^f is computed by additive normalization (shift-and-add):
// for i = 1..N, if the residual >= log2(1 + 2^-i), subtract it and
// multiply y by (1 + 2^-i). With N = sig_width + 4 and Q = sig_width + 8 +
// clog2(N+1) fraction bits, the error of y is below 1/8 ulp (checked
// numerically over the whole f grid for the tested formats). y is then
// rounded to nearest-even with st (exact result not representable) as a
// sticky bit, so z is faithfully rounded: one of the two floating-point
// neighbours of the exact 2^x (exactly 2^x when that is representable).
// Constants: log2(1 + 2^-i), i = 1..72, 128-bit truncated (sig_width <= 64).
module cip_fp_exp2c #(parameter sig_width = 23, parameter exp_width = 8,
                      parameter Q = 36, parameter XW = 52, parameter EW = 16) (
  input  [XW-1:0]                xs,
  input                          st,
  output [sig_width+exp_width:0] z,
  output                         huge,
  output                         tiny,
  output                         inexact,
  output                         zero,
  output                         inf
);
  localparam integer N = sig_width + 4;
  localparam [128*72-1:0] CT = {
    128'h00000000000000000171547652b82fe1,
    128'h000000000000000002e2a8eca5705fc2,
    128'h000000000000000005c551d94ae0bf85,
    128'h00000000000000000b8aa3b295c17f0b,
    128'h0000000000000000171547652b82fe17,
    128'h00000000000000002e2a8eca5705fc2e,
    128'h00000000000000005c551d94ae0bf85d,
    128'h0000000000000000b8aa3b295c17f0bb,
    128'h000000000000000171547652b82fe176,
    128'h0000000000000002e2a8eca5705fc2ec,
    128'h0000000000000005c551d94ae0bf85d2,
    128'h000000000000000b8aa3b295c17f0b8d,
    128'h00000000000000171547652b82fe16bf,
    128'h000000000000002e2a8eca5705fc2c0c,
    128'h000000000000005c551d94ae0bf85254,
    128'h00000000000000b8aa3b295c17f08d93,
    128'h0000000000000171547652b82fe0bed2,
    128'h00000000000002e2a8eca5705fc00c51,
    128'h00000000000005c551d94ae0bf7a5350,
    128'h0000000000000b8aa3b295c17edd9159,
    128'h000000000000171547652b82fd5ecd95,
    128'h0000000000002e2a8eca5705f94c46b5,
    128'h0000000000005c551d94ae0becd33b91,
    128'h000000000000b8aa3b295c17c2912fbd,
    128'h00000000000171547652b82f28cd41e6,
    128'h000000000002e2a8eca5705ce0460d7a,
    128'h000000000005c551d94ae0b3fb3a41aa,
    128'h00000000000b8aa3b295c150e12d1e28,
    128'h0000000000171547652b82456d3ca7a3,
    128'h00000000002e2a8eca5703198602fc8f,
    128'h00000000005c551d94ae006dba2cae3f,
    128'h0000000000b8aa3b295be9c62cf43108,
    128'h000000000171547652b777373c53b460,
    128'h0000000002e2a8eca56d7d1a0254b374,
    128'h0000000005c551d94ad534e22b5e9d3e,
    128'h000000000b8aa3b29593547cf1927029,
    128'h00000000171547652aca53dc4e7c99ab,
    128'h000000002e2a8eca542353424a6f2e04,
    128'h000000005c551d94a28154ab4b6ef0fa,
    128'h00000000b8aa3b292ded61f176e5878f,
    128'h0000000171547651ff85a64e9c143455,
    128'h00000002e2a8eca28db6d64d62a173d4,
    128'h00000005c551d93f561bd366f9cac6a5,
    128'h0000000b8aa3b26796f0425b1ad29a21,
    128'h0000001715476472d8c2f5cd7b85d07a,
    128'h0000002e2a8ec7745d0fc70d55ef73d6,
    128'h0000005c551d89236847b48e625af76e,
    128'h000000b8aa3afb318935c83d742790ee,
    128'h0000017154759a0df533378c33d4d4f5,
    128'h000002e2a8e9c2c776f65fd01efaf723,
    128'h000005c551cdc03d2bb725f519222b06,
    128'h00000b8aa3846b33aaecff08cf68f42e,
    128'h0000171546ac814f867d7a99ac240f17,
    128'h00002e2a8be7ae56e4cc8301d32555f0,
    128'h00005c55120a0c45d2ddcecd66116ab4,
    128'h0000b8aa0cfedcb118de8fd0af9bdfd2,
    128'h00017153bda8f822507ba0acfa95398b,
    128'h0002e2a60a005c95c8cdda0c94035caa,
    128'h0005c5464ec5f4d74ca2cabfb19984eb,
    128'h000b8a7588fd29b1baa4710b59049899,
    128'h0017148ec2a1bfc88e10f006b0c9b096,
    128'h002e27ac5ef2af8615ea75a74def0296,
    128'h005c4994dd0fd1507ea7e50e498deb73,
    128'h00b87c1ff853ab2631d4676d1d817558,
    128'h01709c46d7aac774ad9bd2492f843ade,
    128'h02dfca16dde10a2ff1c6f6002f29e888,
    128'h05b9e5a170b48a629b89f8846042be51,
    128'h0b5d69bac77ec3989b03784b5be08490,
    128'h1663f6fac913167ccc53826144575ac3,
    128'h2b803473f7ad0f3f401624140d175ba2,
    128'h5269e12f346e2bf924afdbfd36bf6d33,
    128'h95c01a39fbd6879fa00b120a068badd1
  };
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;

  wire [Q-1:0]  f  = xs[Q-1:0];
  wire [XW-Q-1:0] ip = xs[XW-1:Q];
  wire [EW-1:0] I  = {{(EW-XW+Q){ip[XW-Q-1]}}, ip};

  wire [Q+1:0] y [0:N];
  wire [Q-1:0] l [0:N];
  assign y[0] = {2'b01, {Q{1'b0}}};
  assign l[0] = f;
  genvar i;
  generate
    for (i = 1; i <= N; i = i + 1) begin : g_st
      wire [127:0]  ce = CT[(i-1)*128 +: 128];
      wire [Q:0]    cr = {1'b0, ce[127 -: Q]} + {{Q{1'b0}}, ce[127-Q]};   // rounded to Q bits
      wire          ge = {1'b0, l[i-1]} >= cr;
      wire [Q:0]    ld = {1'b0, l[i-1]} - cr;
      assign l[i] = ge ? ld[Q-1:0] : l[i-1];
      assign y[i] = ge ? (y[i-1] + (y[i-1] >> i)) : y[i-1];
    end
  endgenerate
  wire [Q+1:0] yn = y[N];
  wire top = yn[Q+1];                                  // y >= 2
  wire [Q+1:0] M = top ? yn : {yn[Q:0], 1'b0};
  wire [EW-1:0] E = I + BIAS + {{(EW-1){1'b0}}, top};
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(Q+2), .EW(EW)) u_rnd (
    .s(1'b0), .E(E), .M(M), .st(st), .rnd(3'd0),
    .z(z), .huge(huge), .tiny(tiny), .inexact(inexact), .zero(zero), .inf(inf));
endmodule
