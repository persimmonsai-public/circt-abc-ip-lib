// cip_fp_divq -- significand quotient for DW_fp_div (internal helper of the
// DW_fp_* family): q = floor(x * 2^K / y) and st = (remainder != 0), for P-bit x, y
// with y's MSB set and x < 2y, so q < 2^(K+1).
//
// Architecture: radix-2 SRT division with a carry-save partial remainder, so a
// row has no carry chain: each of the K+1 rows selects a digit in {-1, 0, 1}
// from a 4-bit estimate of the shifted remainder and adds -q*y with one
// carry-save (3:2) row. The digits are kept as two bit vectors (the +1 and the
// -1 digits), so a row's select signals drive only the remainder row and the
// next row's digit multiplexer.
//
// Overlapped selection: row j+1's digit is selected for each of the three
// possible digits of row j in parallel (from the top bits of row j's three
// possible carry-save results) and row j's digit picks one of them, so the
// recurrence per row is a multiplexer rather than the estimate adder after
// the carry-save row.
// OV selects the rows that do this (it costs area: three estimate adders per
// row instead of one): OV = 1 every row, OV = n > 1 every n-th row, OV = -n
// every row except every n-th, OV = 0 none. Every row selects the same digit
// either way (the overlapped candidates are the top bits of the row's own
// possible results), so OV changes no output.
//
// The end: Q - 1 and Q (Q = qp - qn) are formed in parallel with the
// remainder's sign (a negative remainder takes Q - 1), and the sticky bit is
// a carry-free zero test of the carry-save remainder (of the remainder plus Y
// when it is negative), so no carry chain follows another.
//
// Scaling (w = W / 2^(P+1), Y = y / 2^P in [1/2, 1)): w0 = x / 2^(P+1) <= Y.
// Row j: w[j+1] = 2 w[j] - q[j+1] Y, |w| <= Y, with
//   E = floor(2W / 2^P) from the top four bits of the carry-save words,
//   q = 1 if E >= 0, 0 if E == -1, -1 if E <= -2
// (Ercegovac & Lang, radix-2 carry-save selection, t = 1 fractional bit).
// After n = K+1 rows: x * 2^K / y = Qn + w[n] / Y.
module cip_fp_divq #(parameter P = 24, parameter K = 26, parameter OV = 1) (
  input  [P-1:0] x,
  input  [P-1:0] y,
  output [K:0]   q,
  output         st,
  // the quotient before its conversion: Q = qp - qn - wn (for users that
  // consume the digits directly, DW_fp_invsqrt)
  output [K:0]   qp_o,
  output [K:0]   qn_o,
  output         wn_o
);
  localparam N = P + 4;                 // remainder width (two's complement, mod 2^N)
  localparam R = K + 1;                 // rows (quotient digits)
  wire [N-1:0] ys = {{(N-P-1){1'b0}}, y, 1'b0};   // Y in W units: y * 2

  wire [N-1:0] s [0:R] /*verilator split_var*/;
  wire [N-1:0] c [0:R] /*verilator split_var*/;
  wire [R:0]   dp, dn;                  // digit of row j: +1 (dp[j]) / -1 (dn[j])
  wire [R-1:0] qp, qn_v;                // +1 / -1 digits, row 0 at the MSB
  assign s[0]  = {{(N-P){1'b0}}, x};
  assign c[0]  = {N{1'b0}};

  // digit selection on the top four bits of 2W (mod 16), taken from the
  // words before their shift: e = s[N-2:N-5] + c[N-2:N-5];
  // q = +1 if e >= 0, -1 if e <= -2 (e[3] set and e != -1)
  wire [3:0] e0 = s[0][N-2:N-5] + c[0][N-2:N-5];
  assign {dp[0], dn[0]} = {~e0[3], e0[3] & ~(e0[2:0] == 3'b111)};

  genvar j;
  generate
    for (j = 0; j < R; j = j + 1) begin : g_row
      wire [N-1:0] s2 = {s[j][N-2:0], 1'b0};
      wire [N-1:0] c2 = {c[j][N-2:0], 1'b0};
      wire [N-1:0] hs = s2 ^ c2;
      wire [N-1:0] hc = s2 & c2;
      // the three possible results of this row: q = 1 (add ~ys, +1 in the
      // free carry LSB), q = -1 (add ys), q = 0 (add nothing)
      wire [N-1:0] sp = hs ^ ~ys;
      wire [N-1:0] sn = hs ^ ys;
      wire [N-1:0] mp = hc | (hs & ~ys);
      wire [N-1:0] mn = hc | (hs & ys);
      wire [N-1:0] cp = {mp[N-2:0], 1'b1};
      wire [N-1:0] cn = {mn[N-2:0], 1'b0};
      wire [N-1:0] cz = {hc[N-2:0], 1'b0};
      // the row itself (as one carry-save row with the selected addend, so the
      // digit drives one multiplexer per bit; the three versions above feed
      // only the next row's selection and keep only their top bits)
      wire [N-1:0] d  = dp[j] ? ~ys : (dn[j] ? ys : {N{1'b0}});
      wire [N-1:0] md = hc | (hs & d);
      assign s[j+1] = hs ^ d;
      assign c[j+1] = {md[N-2:0], dp[j]};
      if ((OV > 0 && j % (OV > 0 ? OV : 1) == 0) || (OV < 0 && j % (OV < 0 ? -OV : 1) != (OV < 0 ? -OV - 1 : 0))) begin : g_ov
        // the next row's digit for each digit of this row, picked by this row's digit
        wire [3:0] ep = sp[N-2:N-5] + cp[N-2:N-5];
        wire [3:0] en = sn[N-2:N-5] + cn[N-2:N-5];
        wire [3:0] ez = hs[N-2:N-5] + cz[N-2:N-5];
        wire [1:0] np = {~ep[3], ep[3] & ~(ep[2:0] == 3'b111)};
        wire [1:0] nn = {~en[3], en[3] & ~(en[2:0] == 3'b111)};
        wire [1:0] nz = {~ez[3], ez[3] & ~(ez[2:0] == 3'b111)};
        assign {dp[j+1], dn[j+1]} = dp[j] ? np : (dn[j] ? nn : nz);
      end else begin : g_sel
        // the next row's digit from this row's result (the same bits as above)
        wire [3:0] e = s[j+1][N-2:N-5] + c[j+1][N-2:N-5];
        assign {dp[j+1], dn[j+1]} = {~e[3], e[3] & ~(e[2:0] == 3'b111)};
      end
      assign qp[R-1-j]   = dp[j];
      assign qn_v[R-1-j] = dn[j];
    end
  endgenerate

  // the remainder's sign (carry into the MSB) and carry-free zero tests:
  // a + b == 0 (mod 2^N) iff every bit's a ^ b equals the carry a | b from below
  wire [N-1:0] sf = s[R];
  wire [N-1:0] cf = c[R];
  wire [N-1:0] w   = sf + cf;
  wire         wn  = w[N-1];
  wire [N-1:0] z0  = (sf ^ cf) ^ {(sf[N-2:0] | cf[N-2:0]), 1'b0};
  wire [N-1:0] ts  = sf ^ cf ^ ys;                    // w + ys in carry-save form
  wire [N-1:0] tm  = (sf & cf) | (sf & ys) | (cf & ys);
  wire [N-1:0] tc  = {tm[N-2:0], 1'b0};
  wire [N-1:0] z1  = (ts ^ tc) ^ {(ts[N-2:0] | tc[N-2:0]), 1'b0};
  // Q = qp - qn; with a negative remainder Q - 1 = qp + ~qn
  wire [K:0] qm1 = qp + ~qn_v;
  wire [K:0] q0  = qp + ~qn_v + {{K{1'b0}}, 1'b1};
  assign q  = wn ? qm1 : q0;
  assign qp_o = qp;
  assign qn_o = qn_v;
  assign wn_o = wn;
  assign st = wn ? (|z1) : (|z0);
endmodule
