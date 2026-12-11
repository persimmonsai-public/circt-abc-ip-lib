// cip_fp_isqrt_n -- integer square root with remainder flag for a normalized
// radicand (internal helper of the DW_fp_* family): root = floor(sqrt(x)),
// st = (x != root^2), for x in [2^(W-2), 2^W) (the radicand's top two bits not
// both zero, as DW_fp_sqrt makes it). W must be even. Results for a smaller x
// are not specified.
//
// Architecture: radix-2 SRT square root with a carry-save residual, so a row
// has no carry chain. With X = x / 2^W in [1/4, 1), S[0] = 1 and
// w[0] = X - 1, row j picks s in {-1, 0, 1} from a 5-bit estimate of 2w[j]
// (s = 1 if E >= 0, 0 if E == -1, -1 if E <= -2, E in units of 1/2) and adds
//   s =  1: -(2S + 2^-(j+1)) = -{2S, 0, 1}
//   s = -1:   2S - 2^-(j+1)  =  {2SM, 1, 1}   (SM = S - 2^-j)
// both plain concatenations of the root kept by on-the-fly conversion (S and
// SM). After n = W/2 rows X - S^2 = w 2^-n; a negative w takes SM and the
// remainder w + 2SM + 2^-n.
// Overlapped selection: row j+1's digit is selected for each of the three
// possible digits of row j in parallel (from the top bits of row j's three
// possible carry-save results) and row j's digit picks one of them, so the
// recurrence per row is a multiplexer rather than the estimate adder after the
// carry-save row.
// OV selects the rows that do this (it costs area: three estimate adders per
// row instead of one): OV = 1 every row, OV = n > 1 every n-th row, OV = -n
// every row except every n-th, OV = 0 none. Every row selects the same digit
// either way (the overlapped candidates are the top bits of the row's own
// possible results), so OV changes no output.
// The sticky bit is a carry-free zero test of the carry-save
// residual (and of the corrected residual), in parallel with its sign.
module cip_fp_isqrt_n #(parameter W = 16, parameter OV = 1) (
  input  [W-1:0]   x,
  output [W/2-1:0] root,
  output           st
);
  localparam integer n  = W / 2;
  localparam integer F  = W + 1;          // fractional bits of the residual
  localparam integer WD = F + 4;          // residual width: sign + 3 integer bits

  wire [WD-1:0] s  [0:n] /*verilator split_var*/;
  wire [WD-1:0] c  [0:n] /*verilator split_var*/;
  wire [n:0]    sq [0:n] /*verilator split_var*/;                 // S[j] * 2^j, right-aligned (n+1 bits)
  wire [n:0]    sm [0:n] /*verilator split_var*/;                 // SM[j] * 2^j
  // w[0] = X - 1: X = x / 2^W -> x * 2 in units of 2^-F; minus 2^F
  assign s[0]  = {3'b000, x, 1'b0} - ({{(WD-F-1){1'b0}}, 1'b1, {F{1'b0}}});
  assign c[0]  = {WD{1'b0}};
  assign sq[0] = {{n{1'b0}}, 1'b1};       // S[0] = 1
  assign sm[0] = {(n+1){1'b0}};           // SM[0] = 0

  // digit selection on the bits of 2w at weight 2^-1 and above, taken from
  // the words before their shift: e = s[WD-2:F-2] + c[WD-2:F-2];
  // s = 1 if e >= 0, -1 if e <= -2 (e[4] set and e != -1)
  wire [n:0] dp, dn;                      // digit of row j: +1 / -1
  wire [4:0] e0 = s[0][WD-2:F-2] + c[0][WD-2:F-2];
  assign {dp[0], dn[0]} = {~e0[4], e0[4] & ~(e0[3:0] == 4'b1111)};

  genvar j;
  generate
    for (j = 0; j < n; j = j + 1) begin : g_row
      wire [WD-1:0] s2 = {s[j][WD-2:0], 1'b0};
      wire [WD-1:0] c2 = {c[j][WD-2:0], 1'b0};
      wire pos  = dp[j];
      wire neg  = dn[j];
      wire zero = ~pos & ~neg;
      // T1 = {2S, 0, 1} and T2 = {2SM, 1, 1}, weight of their LSB 2^-(j+1):
      // left-shifted by F - (j+1) into residual units
      wire [WD-1:0] t1 = {{(WD-n-3){1'b0}}, sq[j], 2'b01} << (F - j - 1);
      // -T1 as a plain bit pattern: -{2S, 0, 1} = {~2S, 1, 1}, zeros below
      // (no +1 into the carry word, so the residual bits below the root's
      // weight stay zero and are not built)
      wire [WD-1:0] nt1 = {{(WD-n-3){1'b1}}, ~sq[j], 2'b11} << (F - j - 1);
      wire [WD-1:0] t2 = {{(WD-n-3){1'b0}}, sm[j], 2'b11} << (F - j - 1);
      wire [WD-1:0] hs = s2 ^ c2;
      wire [WD-1:0] hc = s2 & c2;
      // the three possible results: s = 1 (add -t1), s = -1 (add t2),
      // s = 0 (add nothing)
      wire [WD-1:0] sp = hs ^ nt1;
      wire [WD-1:0] sn = hs ^ t2;
      wire [WD-1:0] mp = hc | (hs & nt1);
      wire [WD-1:0] mn = hc | (hs & t2);
      wire [WD-1:0] cp = {mp[WD-2:0], 1'b0};
      wire [WD-1:0] cn = {mn[WD-2:0], 1'b0};
      wire [WD-1:0] cz = {hc[WD-2:0], 1'b0};
      // the row itself (one carry-save row with the selected addend, so the
      // digit drives one multiplexer per bit; the three versions above feed
      // only the next row's selection and keep only their top bits)
      wire [WD-1:0] d  = pos ? nt1 : (neg ? t2 : {WD{1'b0}});
      wire [WD-1:0] md = hc | (hs & d);
      assign s[j+1] = hs ^ d;
      assign c[j+1] = {md[WD-2:0], 1'b0};
      if ((OV > 0 && j % (OV > 0 ? OV : 1) == 0) || (OV < 0 && j % (OV < 0 ? -OV : 1) != (OV < 0 ? -OV - 1 : 0))) begin : g_ov
        wire [4:0] ep = sp[WD-2:F-2] + cp[WD-2:F-2];
        wire [4:0] en = sn[WD-2:F-2] + cn[WD-2:F-2];
        wire [4:0] ez = hs[WD-2:F-2] + cz[WD-2:F-2];
        wire [1:0] np = {~ep[4], ep[4] & ~(ep[3:0] == 4'b1111)};
        wire [1:0] nn = {~en[4], en[4] & ~(en[3:0] == 4'b1111)};
        wire [1:0] nz = {~ez[4], ez[4] & ~(ez[3:0] == 4'b1111)};
        assign {dp[j+1], dn[j+1]} = pos ? np : (neg ? nn : nz);
      end else begin : g_sel
        // the next row's digit from this row's result (the same bits as above)
        wire [4:0] e = s[j+1][WD-2:F-2] + c[j+1][WD-2:F-2];
        assign {dp[j+1], dn[j+1]} = {~e[4], e[4] & ~(e[3:0] == 4'b1111)};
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
