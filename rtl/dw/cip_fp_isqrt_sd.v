// cip_fp_isqrt_sd -- integer square root with remainder flag of a radicand
// given as two words whose low bits may arrive late (internal helper of the
// DW_fp_* family): x = xs + xc - 2^(W+1), root = floor(sqrt(x)),
// st = (x != root^2), for x in [2^(W-2), 2^W) (top two bits not both zero).
// W must be even. Results for any other x are not specified.
//
// Architecture: cip_fp_isqrt_n's radix-2 SRT root (carry-save residual,
// on-the-fly root S / SM, optional overlapped selection OV, the end's
// carry-free zero tests), with the radicand split across the two residual
// words: xs starts in the sum word, and each bit of xc is placed into the
// carry word CE rows before the row whose carry-save row first reaches it
// (until then that position of the carry word is free), so row j needs xc
// (and xs) only down to bit W - 2 - 2 (j + CE). With xs / xc built from the
// digits of an SRT quotient (DW_fp_invsqrt), the root rows thus run as the
// quotient digits arrive instead of after the quotient's carry-propagate
// conversion.
// The bits of xc not yet placed lower the residual the selection sees by less
// than 2^-(j+2CE) (CE >= 1); the digit is therefore selected from a 6-bit
// estimate of 2w (weight 2^-2): s = 1 if e >= 0, 0 if e in {-2, -1},
// -1 if e <= -3, which stays valid for a carry-save estimate error below 1/2
// plus such a positive deficit below 1/4.
module cip_fp_isqrt_sd #(parameter W = 16, parameter OV = 1, parameter CE = 2) (
  input  [W:0]     xs,
  input  [W:0]     xc,
  output [W/2-1:0] root,
  output           st
);
  localparam integer n  = W / 2;
  localparam integer F  = W + 1;          // fractional bits of the residual
  localparam integer WD = F + 4;          // residual width: sign + 3 integer bits

  wire [WD-1:0] s  [0:n] /*verilator split_var*/;
  wire [WD-1:0] c  [0:n] /*verilator split_var*/;
  wire [WD-1:0] ci [0:n-1] /*verilator split_var*/;               // c[j] with row j's xc bits placed
  wire [n:0]    sq [0:n] /*verilator split_var*/;                 // S[j] * 2^j, right-aligned (n+1 bits)
  wire [n:0]    sm [0:n] /*verilator split_var*/;                 // SM[j] * 2^j
  // w[0] = X - 1 with X = x / 2^W: x bit b at residual bit b + 1; the
  // constant -2^F - 2^(F+1) (with xc's bit W, at residual bit F) in the carry
  // word's top four bits
  assign s[0]  = {3'b000, xs, 1'b0};
  assign c[0]  = {4'b1101 + {3'b000, xc[W]}, {F{1'b0}}};
  assign sq[0] = {{n{1'b0}}, 1'b1};       // S[0] = 1
  assign sm[0] = {(n+1){1'b0}};           // SM[0] = 0

  wire [n:0] dp, dn;                      // digit of row j: +1 / -1
  genvar j, b;
  generate
    // xc bit b (b < W) is placed into the carry word at row ji(b), at residual
    // bit b + 1 + ji(b), CE rows before its carry-save row
    // ent(b) = ceil((W - 2 - b) / 2); xc[W] is in c[0]'s constant
    for (j = 0; j < n; j = j + 1) begin : g_inj
      wire [W:0] xm;
      for (b = 0; b <= W; b = b + 1) begin : g_b
        localparam integer ENT = (b >= W - 2) ? 0 : (W - 1 - b) / 2;
        localparam integer JI  = (ENT > CE) ? ENT - CE : 0;
        if (b < W && JI == j) begin : g_put
          assign xm[b] = xc[b];
        end else begin : g_no
          assign xm[b] = 1'b0;
        end
      end
      assign ci[j] = c[j] | ({{(WD-W-1){1'b0}}, xm} << (j + 1));
    end

    // digit selection on 2w at weight 2^-2 and above, from the words before
    // their shift: e = s[WD-2:F-3] + c[WD-2:F-3]
    wire [5:0] e0 = s[0][WD-2:F-3] + ci[0][WD-2:F-3];
    assign {dp[0], dn[0]} = {~e0[5], e0[5] & ~(e0[4:1] == 4'b1111)};

    for (j = 0; j < n; j = j + 1) begin : g_row
      wire [WD-1:0] s2 = {s[j][WD-2:0], 1'b0};
      wire [WD-1:0] c2 = {ci[j][WD-2:0], 1'b0};
      wire pos  = dp[j];
      wire neg  = dn[j];
      wire zero = ~pos & ~neg;
      // -T1 = {~2S, 1, 1} and T2 = {2SM, 1, 1}, weight of their LSB 2^-(j+1)
      wire [WD-1:0] nt1 = {{(WD-n-3){1'b1}}, ~sq[j], 2'b11} << (F - j - 1);
      wire [WD-1:0] t2 = {{(WD-n-3){1'b0}}, sm[j], 2'b11} << (F - j - 1);
      wire [WD-1:0] hs = s2 ^ c2;
      wire [WD-1:0] hc = s2 & c2;
      wire [WD-1:0] d  = pos ? nt1 : (neg ? t2 : {WD{1'b0}});
      wire [WD-1:0] md = hc | (hs & d);
      assign s[j+1] = hs ^ d;
      assign c[j+1] = {md[WD-2:0], 1'b0};
      if ((OV > 0 && j % (OV > 0 ? OV : 1) == 0) || (OV < 0 && j % (OV < 0 ? -OV : 1) != (OV < 0 ? -OV - 1 : 0))) begin : g_ov
        // the next row's digit for each digit of this row, picked by this row's digit
        wire [WD-1:0] sp = hs ^ nt1;
        wire [WD-1:0] sn = hs ^ t2;
        wire [WD-1:0] mp = hc | (hs & nt1);
        wire [WD-1:0] mn = hc | (hs & t2);
        wire [WD-1:0] cp = {mp[WD-2:0], 1'b0};
        wire [WD-1:0] cn = {mn[WD-2:0], 1'b0};
        wire [WD-1:0] cz = {hc[WD-2:0], 1'b0};
        wire [5:0] ep = sp[WD-2:F-3] + cp[WD-2:F-3];
        wire [5:0] en = sn[WD-2:F-3] + cn[WD-2:F-3];
        wire [5:0] ez = hs[WD-2:F-3] + cz[WD-2:F-3];
        wire [1:0] np = {~ep[5], ep[5] & ~(ep[4:1] == 4'b1111)};
        wire [1:0] nn = {~en[5], en[5] & ~(en[4:1] == 4'b1111)};
        wire [1:0] nz = {~ez[5], ez[5] & ~(ez[4:1] == 4'b1111)};
        assign {dp[j+1], dn[j+1]} = pos ? np : (neg ? nn : nz);
      end else begin : g_sel
        wire [5:0] e = s[j+1][WD-2:F-3] + c[j+1][WD-2:F-3];
        assign {dp[j+1], dn[j+1]} = {~e[5], e[5] & ~(e[4:1] == 4'b1111)};
      end
      assign sq[j+1] = pos  ? {sq[j][n-1:0], 1'b1} :
                       zero ? {sq[j][n-1:0], 1'b0} : {sm[j][n-1:0], 1'b1};
      assign sm[j+1] = pos  ? {sq[j][n-1:0], 1'b0} :
                       zero ? {sm[j][n-1:0], 1'b1} : {sm[j][n-1:0], 1'b0};
    end
  endgenerate

  // sign of w = s + c, and carry-free zero tests: a + b == 0 (mod 2^WD) iff
  // every bit's a ^ b equals the carry a | b from below
  wire [WD-1:0] sf = s[n];
  wire [WD-1:0] cf = c[n];
  wire [WD-1:0] w  = sf + cf;
  wire          wn = w[WD-1];
  // remainder correction 2SM + 2^-n, in units of 2^-F: {SM, 1} << (F - n)
  wire [WD-1:0] corr = {{(WD-n-2){1'b0}}, sm[n], 1'b1} << (F - n);
  wire [WD-1:0] z0 = (sf ^ cf) ^ {(sf[WD-2:0] | cf[WD-2:0]), 1'b0};
  wire [WD-1:0] ts = sf ^ cf ^ corr;
  wire [WD-1:0] tm = (sf & cf) | (sf & corr) | (cf & corr);
  wire [WD-1:0] tc = {tm[WD-2:0], 1'b0};
  wire [WD-1:0] z1 = (ts ^ tc) ^ {(ts[WD-2:0] | tc[WD-2:0]), 1'b0};
  assign root = wn ? sm[n][n-1:0] : sq[n][n-1:0];
  assign st   = wn ? (|z1) : (|z0);
endmodule
