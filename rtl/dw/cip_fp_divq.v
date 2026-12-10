// cip_fp_divq -- significand quotient for DW_fp_div (internal helper of the
// DW_fp_* family): q = floor(x * 2^K / y) and st = (remainder != 0), for P-bit x, y
// with y's MSB set and x < 2y, so q < 2^(K+1).
//
// Architecture: radix-2 SRT division with a carry-save partial remainder, so a
// row has no carry chain: each of the K+1 rows selects a digit in {-1, 0, 1}
// from a 4-bit estimate of the shifted remainder, adds -q*y with one carry-save
// (3:2) row, and converts the digits on the fly (Q and Q-1 kept side by side).
// One carry-propagate add at the end gives the remainder's sign (a negative
// remainder takes Q-1) and the sticky bit. The digits are kept as two bit
// vectors (the +1 and the -1 digits) and subtracted once at the end, so a
// row's select signals drive only the remainder row.
//
// Scaling (w = W / 2^(P+1), Y = y / 2^P in [1/2, 1)): w0 = x / 2^(P+1) <= Y.
// Row j: w[j+1] = 2 w[j] - q[j+1] Y, |w| <= Y, with
//   E = floor(2W / 2^P) from the top four bits of the carry-save words,
//   q = 1 if E >= 0, 0 if E == -1, -1 if E <= -2
// (Ercegovac & Lang, radix-2 carry-save selection, t = 1 fractional bit).
// After n = K+1 rows: x * 2^K / y = Qn + w[n] / Y.
module cip_fp_divq #(parameter P = 24, parameter K = 26) (
  input  [P-1:0] x,
  input  [P-1:0] y,
  output [K:0]   q,
  output         st
);
  localparam N = P + 4;                 // remainder width (two's complement, mod 2^N)
  localparam R = K + 1;                 // rows (quotient digits)
  wire [N-1:0] ys = {{(N-P-1){1'b0}}, y, 1'b0};   // Y in W units: y * 2

  wire [N-1:0] s [0:R] /*verilator split_var*/;
  wire [N-1:0] c [0:R] /*verilator split_var*/;
  wire [R-1:0] qp, qn_v;                // +1 / -1 digits, row 0 at the MSB
  assign s[0]  = {{(N-P){1'b0}}, x};
  assign c[0]  = {N{1'b0}};

  genvar j;
  generate
    for (j = 0; j < R; j = j + 1) begin : g_row
      wire [N-1:0] s2 = {s[j][N-2:0], 1'b0};
      wire [N-1:0] c2 = {c[j][N-2:0], 1'b0};
      // digit selection on the top four bits of 2W (mod 16)
      wire [3:0] e = s2[N-1:N-4] + c2[N-1:N-4];
      wire neg  = e[3];
      wire pos  = ~e[3];                              // E >= 0: q = 1
      wire zero = e[3] & (e[2:0] == 3'b111);          // E == -1: q = 0
      wire qn   = neg & ~zero;                        // E <= -2: q = -1
      // addend: q=1 -> ~ys (+1 below), q=-1 -> ys, q=0 -> 0
      wire [N-1:0] d = pos ? ~ys : (qn ? ys : {N{1'b0}});
      wire [N-1:0] sum = s2 ^ c2 ^ d;
      wire [N-1:0] cy  = (s2 & c2) | (s2 & d) | (c2 & d);
      assign s[j+1] = sum;
      assign c[j+1] = {cy[N-2:0], pos};               // +1 of the subtraction in the free LSB
      assign qp[R-1-j]   = pos;
      assign qn_v[R-1-j] = qn;
    end
  endgenerate

  wire [N-1:0] w   = s[R] + c[R];                     // the final remainder
  wire         wn  = w[N-1];
  wire [N-1:0] wpy = w + ys;                          // corrected remainder when negative
  // Q = qp - qn; with a negative remainder Q - 1 = qp + ~qn
  wire [K:0] qsum = qp + ~qn_v + {{K{1'b0}}, ~wn};
  assign q  = qsum;
  assign st = wn ? (|wpy) : (|w);
endmodule
