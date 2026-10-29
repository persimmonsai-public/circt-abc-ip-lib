// DW_sqrt -- integer square root.  root = floor(sqrt(a)).
//   tc_mode = 1: a is two's complement and the root of |a| is returned
//   (the public material does not say what a negative input gives).
// Architecture: digit-by-digit (restoring), one row per root bit.
module DW_sqrt #(parameter width = 8, parameter tc_mode = 0) (
  input  [width-1:0]         a,
  output [(width+1)/2-1:0]   root
);
  localparam integer R  = (width + 1) / 2;     // root bits
  localparam integer AW = 2 * R;               // a padded to an even width
  wire neg = (tc_mode != 0) & a[width-1];
  wire [width-1:0] ua = neg ? (~a + 1'b1) : a;
  wire [AW-1:0]    x  = {{(AW-width+1){1'b0}}, ua};

  wire [R+1:0] rem [0:R];      // partial remainder
  wire [R-1:0] q   [0:R];      // root so far (low bits valid)
  assign rem[0] = {(R+2){1'b0}};
  assign q[0]   = {R{1'b0}};
  genvar i;
  generate
    for (i = 0; i < R; i = i + 1) begin : g_row
      // bring down the next two bits of x
      wire [R+3:0] t   = {rem[i], x[AW-1-2*i -: 2]};
      // trial subtrahend: (q << 2) | 1
      wire [R+3:0] sub = {q[i], 2'b01};
      wire [R+3:0] d   = t - sub;
      wire ok = ~d[R+3];
      wire [R+3:0] nr  = ok ? d : t;
      assign rem[i+1] = nr[R+1:0];
      wire [R:0] qn = {q[i], ok};
      assign q[i+1]   = qn[R-1:0];
    end
  endgenerate
  assign root = q[R];
endmodule
