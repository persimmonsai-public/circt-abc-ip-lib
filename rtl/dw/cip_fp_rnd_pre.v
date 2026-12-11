// cip_fp_rnd_pre -- the first half of cip_fp_rnd (internal helper of the DW_fp_* family): the subnormal shift, the
// sticky bit and the rounding decision. cip_fp_rnd is cip_fp_rnd_pre and cip_fp_rnd_post wired together (see its header
// for the function); a pipelined block may put registers between the two halves.
// Out: mz (exact zero), den (subnormal), ef (the exponent field before the increment), kept (the P kept bits), inc (the
// increment), lost (guard or sticky), tz (the tininess exception: E = 0 and the unbounded rounding carries out).
// NOEXC = 1: the caller guarantees 1 <= E < 2^exp_width - 2 (no subnormal and no overflow result is possible), so
// the subnormal shift is left out. DSHMAX > 0: the caller guarantees E >= 1 - DSHMAX (a subnormal result is
// shifted by at most DSHMAX positions), so the subnormal shifter has only that range.
module cip_fp_rnd_pre #(parameter sig_width = 23, parameter exp_width = 8,
                        parameter MW = 27, parameter EW = 12, parameter NOEXC = 0, parameter DSHMAX = 0) (
  input                 s,
  input  [EW-1:0]       E,
  input  [MW-1:0]       M,
  input                 st,
  input  [2:0]          rnd,
  output                mz,
  output                den,
  output [EW-1:0]       ef,
  output [sig_width:0]  kept,
  output                inc,
  output                lost,
  output                tz
);
  localparam integer P  = sig_width + 1;
  localparam integer DL = (DSHMAX > 0 && DSHMAX < MW) ? DSHMAX : MW;   // largest subnormal shift
  localparam integer SW = $clog2(DL + 1) + 1;

  assign mz  = ~|M & ~st;                    // exact zero
  assign den = (NOEXC != 0) ? 1'b0 : ($signed(E) < $signed({{(EW-1){1'b0}}, 1'b1}));
  // subnormal: shift right by 1 - E (clamped) collecting a sticky bit
  wire [EW-1:0] d = {{(EW-1){1'b0}}, 1'b1} - E;
  wire [SW-1:0] dsh = (d > DL) ? DL : d[SW-1:0];
  wire [MW-1:0] Md;
  wire          sd;
  cip_fp_rsh #(.W(MW), .SW(SW)) u_den (.a(M), .sh(den ? dsh : {SW{1'b0}}), .y(Md), .st(sd));

  // rounding increment for keep = x[MW-1:MW-P], guard = next bit, sticky = rest
  wire rne = (rnd == 3'd0) | (rnd == 3'd6) | (rnd == 3'd7);
  assign kept = Md[MW-1:MW-P];
  wire g  = Md[MW-P-1];
  wire sk = ((MW > P + 1) ? (|(Md << (P + 1))) : 1'b0) | sd | st;
  assign inc = rne ? (g & (sk | kept[0]))
             : (rnd == 3'd1) ? 1'b0
             : (rnd == 3'd2) ? (~s & (g | sk))
             : (rnd == 3'd3) ? (s & (g | sk))
             : (rnd == 3'd4) ? g
             : (g | sk);                                 // 5: away from zero
  assign lost = g | sk;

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
  assign tz = (E == {EW{1'b0}}) & (&ku) & incu;
  assign ef = den ? {EW{1'b0}} : E;
endmodule
