// cip_fp_rnd_post -- the second half of cip_fp_rnd (internal helper of the DW_fp_* family): the increment of
// {exponent, fraction}, overflow, the result and its flags, from cip_fp_rnd_pre's outputs (see cip_fp_rnd's header).
// Overflow is decided from ef and the increment's carry out of the fraction, in parallel with the increment.
// NOEXC = 1: the caller guarantees ef < 2^exp_width - 2 (no overflow is possible).
module cip_fp_rnd_post #(parameter sig_width = 23, parameter exp_width = 8, parameter EW = 12,
                         parameter NOEXC = 0) (
  input                          s,
  input  [2:0]                   rnd,
  input                          mz,
  input                          den,
  input  [EW-1:0]                ef,
  input  [sig_width:0]           kept,
  input                          inc,
  input                          lost,
  input                          tz,
  output [sig_width+exp_width:0] z,
  output                         huge,
  output                         tiny,
  output                         inexact,
  output                         zero,
  output                         inf
);
  localparam [EW-1:0] EMAX1 = (1 << exp_width) - 1;   // all-ones exponent field
  wire rne = (rnd == 3'd0) | (rnd == 3'd6) | (rnd == 3'd7);
  // {exponent, fraction} + increment: a carry out of the fraction bumps the
  // exponent (subnormal -> MinNorm, 1.11..1 -> next binade)
  wire [EW+sig_width-1:0] sum = {ef, kept[sig_width-1:0]} + {{(EW+sig_width-1){1'b0}}, inc};
  wire [EW-1:0] er = sum[EW+sig_width-1:sig_width];
  wire [sig_width-1:0] fr = sum[sig_width-1:0];

  // er = ef + (inc & all-ones fraction): er >= EMAX1 without waiting for the sum
  wire fcy = inc & (&kept[sig_width-1:0]);
  wire ovf = ($signed(ef) >= $signed(EMAX1)) | ((ef == EMAX1 - 1'b1) & fcy);
  assign huge = (NOEXC != 0) ? 1'b0 : (~mz & ~den & ovf);
  assign tiny = ~mz & den & ~tz;
  assign inexact = ~mz & (lost | huge);
  wire to_inf = rne | (rnd == 3'd4) | (rnd == 3'd5) | ((rnd == 3'd2) & ~s) | ((rnd == 3'd3) & s);
  wire [exp_width-1:0] emax1 = EMAX1[exp_width-1:0];
  wire [sig_width+exp_width-1:0] mag =
      mz   ? {(sig_width+exp_width){1'b0}}
    : huge ? (to_inf ? {emax1, {sig_width{1'b0}}} : {emax1 - 1'b1, {sig_width{1'b1}}})
    : {er[exp_width-1:0], fr};
  assign z    = {s, mag};
  assign zero = ~|mag;
  assign inf  = huge & to_inf;
endmodule
