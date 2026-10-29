// cip_fp_rnd -- round an exact (or sticky-extended) result into the IEEE
// format (internal helper of the DW_fp_* family).
//
// Input value: (-1)^s * 2^(E - bias) * M / 2^(MW-1), plus "a little more"
// when st = 1 (bits below M's LSB were nonzero). M must be normalized
// (M[MW-1] = 1) or zero; E is signed (EW bits) and may lie outside the
// format's range. MW >= sig_width + 2.
//
// rnd: 0 nearest-even, 1 toward zero, 2 toward +inf, 3 toward -inf,
//      4 nearest with ties away from zero, 5 away from zero; 6 and 7 are
//      reserved and behave like 0. The whole encoding is library-defined
//      (doc/families/fp.md) and may differ from the vendor components.
// Flags: huge = overflow (rounded with unbounded exponent above MaxNorm);
//        tiny = nonzero result whose rounding with an unbounded exponent
//        is below MinNorm (IEEE "after rounding" tininess), exact or not;
//        inexact = z differs from the exact value; zero / inf describe z.
// Overflow gives inf or MaxNorm by mode; results below MinNorm are
// rounded as subnormals (gradual underflow).
module cip_fp_rnd #(parameter sig_width = 23, parameter exp_width = 8,
                    parameter MW = 27, parameter EW = 12) (
  input                          s,
  input  [EW-1:0]                E,
  input  [MW-1:0]                M,
  input                          st,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output                         huge,
  output                         tiny,
  output                         inexact,
  output                         zero,
  output                         inf
);
  localparam integer P  = sig_width + 1;
  localparam integer SW = $clog2(MW + 1) + 1;
  localparam [EW-1:0] EMAX1 = (1 << exp_width) - 1;   // all-ones exponent field

  wire mz  = ~|M & ~st;                      // exact zero
  wire den = $signed(E) < $signed({{(EW-1){1'b0}}, 1'b1});
  // subnormal: shift right by 1 - E (clamped) collecting a sticky bit
  wire [EW-1:0] d = {{(EW-1){1'b0}}, 1'b1} - E;
  wire [SW-1:0] dsh = (d > MW) ? MW : d[SW-1:0];
  wire [MW-1:0] Md;
  wire          sd;
  cip_fp_rsh #(.W(MW), .SW(SW)) u_den (.a(M), .sh(den ? dsh : {SW{1'b0}}), .y(Md), .st(sd));

  // rounding increment for keep = x[MW-1:MW-P], guard = next bit, sticky = rest
  wire rne = (rnd == 3'd0) | (rnd == 3'd6) | (rnd == 3'd7);
  wire [P-1:0] kept = Md[MW-1:MW-P];
  wire g  = Md[MW-P-1];
  wire sk = ((MW > P + 1) ? (|(Md << (P + 1))) : 1'b0) | sd | st;
  wire inc = rne ? (g & (sk | kept[0]))
           : (rnd == 3'd1) ? 1'b0
           : (rnd == 3'd2) ? (~s & (g | sk))
           : (rnd == 3'd3) ? (s & (g | sk))
           : (rnd == 3'd4) ? g
           : (g | sk);                                   // 5: away from zero

  // the same decision at the normalized position (unbounded exponent), for tininess
  wire [P-1:0] ku = M[MW-1:MW-P];
  wire gu = M[MW-P-1];
  wire su = ((MW > P + 1) ? (|(M << (P + 1))) : 1'b0) | st;
  wire incu = rne ? (gu & (su | ku[0]))
            : (rnd == 3'd1) ? 1'b0
            : (rnd == 3'd2) ? (~s & (gu | su))
            : (rnd == 3'd3) ? (s & (gu | su))
            : (rnd == 3'd4) ? gu
            : (gu | su);
  wire carry_u = (&ku) & incu;

  // {exponent, fraction} + increment: a carry out of the fraction bumps the
  // exponent (subnormal -> MinNorm, 1.11..1 -> next binade)
  wire [EW-1:0] ef = den ? {EW{1'b0}} : E;
  wire [EW+sig_width-1:0] sum = {ef, kept[P-2:0]} + {{(EW+sig_width-1){1'b0}}, inc};
  wire [EW-1:0] er = sum[EW+sig_width-1:sig_width];
  wire [sig_width-1:0] fr = sum[sig_width-1:0];

  assign huge = ~mz & ~den & ($signed(er) >= $signed(EMAX1));
  assign tiny = ~mz & den & ~((E == {EW{1'b0}}) & carry_u);
  wire   lost = g | sk;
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
