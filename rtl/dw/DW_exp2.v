// DW_exp2 -- fixed-point base-2 exponential: z = 2^a.
// Interface: Synopsys public template DW_exp2_inst.v / _inst.vhd
// (parameters op_width, arch, err_range; ports a, z).
// Format (from the public chisel-chipware CW_exp2 table, which documents
// the same function): a is an op_width-bit fraction, x = a / 2^op_width in
// [0, 1); z = 2^x in [1, 2) with one integer bit, z / 2^(op_width-1); the
// MSB of z is always 1.
// Accuracy contract (library-defined, doc/families/fxp.md): faithful,
// |z - 2^x * 2^(op_width-1)| < 1 (one ulp of z), and z is exact for a = 0.
// Holds for every err_range (err_range = 2 gets the err_range = 1 result).
// arch, err_range: accepted and ignored. 2 <= op_width <= 60.
//
// Shift-and-add: for i = 1..N, if the residual r >= log2(1 + 2^-i), subtract
// it and multiply y by (1 + 2^-i). N = op_width + 3 iterations, Q =
// op_width + 4 + clog2(N+1) fraction bits; the error of y before the final
// rounding to nearest is below 0.52 * 2^-op_width (about a quarter ulp of
// z, doc/families/fxp.md), so z is within 0.76 ulp of 2^x.
module DW_exp2 #(parameter op_width = 8, parameter arch = 2, parameter err_range = 1) (
  input  [op_width-1:0] a,
  output [op_width-1:0] z
);
  localparam integer n = op_width;
  localparam integer N = n + 3;
  localparam integer Q = n + 4 + $clog2(N + 1);
  localparam integer S = Q - n + 1;            // y fraction bits dropped by the rounding

  wire [N*Q-1:0] c;
  wire [Q-1:0]   k_unused;
  cip_fx_ctab #(.KIND(0), .N(N), .Q(Q)) u_tab (.c(c), .k(k_unused));

  wire [Q-1:0]   r [0:N];
  wire [Q+1:0]   y [0:N];
  assign r[0] = {a, {(Q-n){1'b0}}};
  assign y[0] = {2'b01, {Q{1'b0}}};
  genvar i;
  generate
    for (i = 1; i <= N; i = i + 1) begin : g_st
      wire [Q-1:0] ci = c[(i-1)*Q +: Q];
      wire [Q:0]   d  = {1'b0, r[i-1]} - {1'b0, ci};
      wire         ge = ~d[Q];
      assign r[i] = ge ? d[Q-1:0] : r[i-1];
      assign y[i] = ge ? (y[i-1] + (y[i-1] >> i)) : y[i-1];
    end
  endgenerate

  wire [Q+1:0] yn = y[N];
  wire [n+1:0] zr = {1'b0, yn[Q+1:S]} + {{(n+1){1'b0}}, yn[S-1]};
  wire         ov = |zr[n+1:n];                // rounded to 2.0 (or beyond): saturate
  assign z = ov ? {n{1'b1}} : zr[n-1:0];
endmodule
