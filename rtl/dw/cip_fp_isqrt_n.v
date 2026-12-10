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
module cip_fp_isqrt_n #(parameter W = 16) (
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

  genvar j;
  generate
    for (j = 0; j < n; j = j + 1) begin : g_row
      wire [WD-1:0] s2 = {s[j][WD-2:0], 1'b0};
      wire [WD-1:0] c2 = {c[j][WD-2:0], 1'b0};
      // E = floor(2w / 2^-1): the bits of 2w at weight 2^-1 and above
      wire [4:0] e = s2[WD-1:F-1] + c2[WD-1:F-1];
      wire pos  = ~e[4];
      wire zero = e[4] & (e[3:0] == 4'b1111);
      wire neg  = e[4] & ~zero;
      // T1 = {2S, 0, 1} and T2 = {2SM, 1, 1}, weight of their LSB 2^-(j+1):
      // left-shifted by F - (j+1) into residual units
      wire [WD-1:0] t1 = {{(WD-n-3){1'b0}}, sq[j], 2'b01} << (F - j - 1);
      wire [WD-1:0] t2 = {{(WD-n-3){1'b0}}, sm[j], 2'b11} << (F - j - 1);
      wire [WD-1:0] d  = pos ? ~t1 : (neg ? t2 : {WD{1'b0}});
      wire [WD-1:0] sum = s2 ^ c2 ^ d;
      wire [WD-1:0] cy  = (s2 & c2) | (s2 & d) | (c2 & d);
      assign s[j+1] = sum;
      assign c[j+1] = {cy[WD-2:0], pos};             // +1 of the subtraction
      assign sq[j+1] = pos  ? {sq[j][n-1:0], 1'b1} :
                       zero ? {sq[j][n-1:0], 1'b0} : {sm[j][n-1:0], 1'b1};
      assign sm[j+1] = pos  ? {sq[j][n-1:0], 1'b0} :
                       zero ? {sm[j][n-1:0], 1'b1} : {sm[j][n-1:0], 1'b0};
    end
  endgenerate

  wire [WD-1:0] w  = s[n] + c[n];
  wire          wn = w[WD-1];
  // remainder correction 2SM + 2^-n, in units of 2^-F: {SM, 1} << (F - n)
  wire [WD-1:0] corr = {{(WD-n-2){1'b0}}, sm[n], 1'b1} << (F - n);
  wire [WD-1:0] wc   = w + corr;
  assign root = wn ? sm[n][n-1:0] : sq[n][n-1:0];
  assign st   = wn ? (|wc) : (|w);
endmodule
