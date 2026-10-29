// cip_fp_fix -- |a| of a finite IEEE value as an unsigned fixed-point
// number with QF fraction bits and MI integer bits (internal helper of
// DW_fp_exp2 / DW_fp_exp): X = floor(|a| * 2^QF), lost = bits below were
// nonzero. |a| >= 2^MI saturates X to all ones (sat = 1).
module cip_fp_fix #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter MI = 13, parameter QF = 36, parameter EW = 16) (
  input  [exp_width-1:0] e,
  input  [sig_width:0]   m,
  output [MI+QF-1:0]     X,
  output                 lost,
  output                 sat
);
  localparam integer XW = MI + QF;
  localparam integer SW = $clog2(XW + sig_width + 2) + 1;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  // |a| = m * 2^(k - sig_width), k = e - bias
  wire [EW-1:0] k  = {{(EW-exp_width){1'b0}}, e} - BIAS;
  wire [EW-1:0] sh = k + (QF - sig_width);              // left shift of m
  assign sat = $signed(k) >= MI;
  wire left = ~sh[EW-1];
  wire [EW-1:0] rsh = -sh;
  wire [XW-1:0] me = {{(XW-sig_width-1){1'b0}}, m};
  wire [XW-1:0] xl = me << sh[SW-1:0];
  wire [XW-1:0] xr;
  wire          rl;
  cip_fp_rsh #(.W(XW), .SW(EW)) u_r (.a(me), .sh(left ? {EW{1'b0}} : rsh), .y(xr), .st(rl));
  assign X    = sat ? {XW{1'b1}} : left ? xl : xr;
  assign lost = sat | (~left & rl);
endmodule
