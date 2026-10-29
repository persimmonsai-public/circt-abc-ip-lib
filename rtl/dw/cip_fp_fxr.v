// cip_fp_fxr -- round an exact unsigned fixed-point magnitude into the IEEE
// format (internal helper of DW_fp_sum4, DW_fp_dp3 and DW_fp_dp4).
//
// Input value: (-1)^s * R * 2^(ESH - (AW - 1) - bias), with R exact (AW
// bits, any leading-zero count). R is normalized by its leading-zero count
// and cut to its top P+2 bits plus one jammed sticky bit (the bits below
// can only reach the sticky position), then rounded by cip_fp_rnd.
// R = 0 gives an exact zero with sign s.
module cip_fp_fxr #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter AW = 64, parameter ESH = 0) (
  input                          s,
  input  [AW-1:0]                R,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output                         huge,
  output                         tiny,
  output                         inexact,
  output                         zero,
  output                         inf
);
  localparam integer P  = sig_width + 1;
  localparam integer MW = P + 3;
  localparam integer CW = $clog2(AW + 1);
  localparam integer EW = exp_width + CW + 4;
  localparam [EW-1:0] EB = ESH;

  wire [CW-1:0] lz;
  cip_fp_lzc #(.W(AW), .CW(CW)) u_lz (.a(R), .cnt(lz));
  wire [AW-1:0] Rn = R << lz;
  wire [MW-1:0] M  = {Rn[AW-1 -: MW-1], |Rn[AW-MW:0]};
  wire [EW-1:0] E  = EB - {{(EW-CW){1'b0}}, lz};
  cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(MW), .EW(EW)) u_rnd (
    .s(s), .E(E), .M(M), .st(1'b0), .rnd(rnd),
    .z(z), .huge(huge), .tiny(tiny), .inexact(inexact), .zero(zero), .inf(inf));
endmodule
