// CW_rotatel -- rotate left (ChipWare interface; no DesignWare counterpart).
//   Z = A rotated left by SH positions, SH taken mod wA.
module CW_rotatel #(parameter wA = 2, parameter wSH = 1) (
  input  [wA-1:0]  A,
  input  [wSH-1:0] SH,
  output [wA-1:0]  Z
);
  wire [wA-1:0] st [0:wSH];
  wire [wA-1:0] a_r, z_r;              // bit-reversed (right = reversed left)
  genvar i, k;
  generate
    for (i = 0; i < wA; i = i + 1) begin : g_rev
      assign a_r[i] = A[wA-1-i];
      assign z_r[i] = st[wSH][wA-1-i];
    end
  endgenerate
  assign st[0] = A;
  generate
    for (k = 0; k < wSH; k = k + 1) begin : g_rot
      localparam integer R = (1 << k) % wA;  // stage k: left by 2^k mod wA
      wire [2*wA-1:0] dbl = {st[k], st[k]};
      assign st[k+1] = SH[k] ? dbl[2*wA-1-R -: wA] : st[k];
    end
  endgenerate
  assign Z = st[wSH];
endmodule
