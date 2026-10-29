// DW_rbsh -- barrel shifter (rotator), preferred direction right.
//   SH_TC = 0: SH is unsigned, B = A rotated right by SH.
//   SH_TC = 1: SH is two's complement; SH < 0 rotates left by -SH.
//   Rotation amounts are taken mod A_width.
module DW_rbsh #(parameter A_width = 8, parameter SH_width = 3) (
  input  [A_width-1:0]  A,
  input  [SH_width-1:0] SH,
  input                 SH_TC,
  output [A_width-1:0]  B
);
  localparam integer W = A_width;
  wire              neg  = SH_TC & SH[SH_width-1];
  wire [SH_width:0] mag  = neg ? ({1'b0, ~SH} + 1'b1) : {1'b0, SH};
  wire              left = neg;
  // A right rotation is a left rotation of the bit-reversed word.
  wire [W-1:0] a_r, rot_r;
  wire [W-1:0] st [0:SH_width+1];
  genvar i, k;
  generate
    for (i = 0; i < W; i = i + 1) begin : g_rev
      assign a_r[i]   = A[W-1-i];
      assign rot_r[i] = st[SH_width+1][W-1-i];
    end
  endgenerate
  assign st[0] = left ? A : a_r;
  generate
    for (k = 0; k <= SH_width; k = k + 1) begin : g_rot
      localparam integer R = (1 << k) % W;
      wire [2*W-1:0] dbl = {st[k], st[k]};
      assign st[k+1] = mag[k] ? dbl[2*W-1-R -: W] : st[k];
    end
  endgenerate
  assign B = left ? st[SH_width+1] : rot_r;
endmodule
