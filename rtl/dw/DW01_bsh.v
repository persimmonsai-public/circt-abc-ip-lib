// DW01_bsh -- barrel shifter: B = A rotated left by SH (mod A_width).
module DW01_bsh #(parameter A_width = 8, parameter SH_width = 3) (
  input  [A_width-1:0]  A,
  input  [SH_width-1:0] SH,
  output [A_width-1:0]  B
);
  // log-depth rotator: stage k rotates by 2^k (mod A_width) when SH[k].
  wire [A_width-1:0] stage [0:SH_width];
  assign stage[0] = A;
  genvar k;
  generate
    for (k = 0; k < SH_width; k = k + 1) begin : g_stage
      localparam integer R = (1 << k) % A_width;
      wire [2*A_width-1:0] dbl = {stage[k], stage[k]};
      wire [A_width-1:0] rot = dbl[2*A_width-1-R -: A_width];
      assign stage[k+1] = SH[k] ? rot : stage[k];
    end
  endgenerate
  assign B = stage[SH_width];
endmodule
