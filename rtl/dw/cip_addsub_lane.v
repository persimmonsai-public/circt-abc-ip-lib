// cip_addsub_lane -- internal helper (carries no vendor name): one lane of
// DW_addsub_dx. With ci, sub, tc, sat and avg it computes, as integers,
//   E = x + y + ci (sub = 0) or x - y - ci (sub = 1),
// x and y read as two's complement when tc = 1 and unsigned otherwise;
//   V = floor(E / 2) when avg = 1, else E;
//   s = V clamped to the lane's range when sat = 1, else V mod 2^n.
// co is the raw carry of the n-bit unsigned add (borrow for a subtract),
// independent of tc, sat and avg.
module cip_addsub_lane #(parameter n = 8) (
  input  [n-1:0] x,
  input  [n-1:0] y,
  input          ci,
  input          sub,
  input          tc,
  input          sat,
  input          avg,
  output [n-1:0] s,
  output         co
);
  wire [n+1:0] X = {{2{tc & x[n-1]}}, x};
  wire [n+1:0] Y = {{2{tc & y[n-1]}}, y};
  wire [n+1:0] E = sub ? (X - Y - ci) : (X + Y + ci);   // exact in n+2 bits
  wire [n+1:0] V = avg ? {E[n+1], E[n+1:1]} : E;
  // V in range: tc -> V[n+1:n-1] all equal; unsigned -> V[n+1:n] == 0
  wire over  = tc ? (~V[n+1] & (V[n] | V[n-1])) : (~V[n+1] & V[n]);
  wire under = tc ? ( V[n+1] & ~(V[n] & V[n-1])) : V[n+1];
  wire [n-1:0] vmax = tc ? {1'b0, {(n-1){1'b1}}} : {n{1'b1}};
  wire [n-1:0] vmin = tc ? {1'b1, {(n-1){1'b0}}} : {n{1'b0}};
  assign s = (sat & over) ? vmax : (sat & under) ? vmin : V[n-1:0];
  wire [n:0] U = sub ? ({1'b0, x} - {1'b0, y} - ci) : ({1'b0, x} + {1'b0, y} + ci);
  assign co = U[n];
endmodule
