// cip_fp_isqrt -- integer square root with remainder flag (internal helper
// of the DW_fp_* family): root = floor(sqrt(x)), st = (x != root^2).
// W must be even. Architecture: digit-by-digit restoring, one row per bit.
module cip_fp_isqrt #(parameter W = 16) (
  input  [W-1:0]   x,
  output [W/2-1:0] root,
  output           st
);
  localparam integer R = W / 2;
  wire [R+1:0] rem [0:R];
  wire [R-1:0] q   [0:R];
  assign rem[0] = {(R+2){1'b0}};
  assign q[0]   = {R{1'b0}};
  genvar i;
  generate
    for (i = 0; i < R; i = i + 1) begin : g_row
      wire [R+3:0] t   = {rem[i], x[W-1-2*i -: 2]};
      wire [R+3:0] sub = {q[i], 2'b01};
      wire [R+3:0] d   = t - sub;
      wire ok = ~d[R+3];
      wire [R+3:0] nr  = ok ? d : t;
      assign rem[i+1] = nr[R+1:0];
      wire [R:0] qn = {q[i], ok};
      assign q[i+1] = qn[R-1:0];
    end
  endgenerate
  assign root = q[R];
  assign st   = |rem[R];
endmodule
