// DW_mult_dx -- duplex multiplier.
//   dplx = 0: product = a * b (width x width, two's complement when tc = 1).
//   dplx = 1: two independent products, two's complement when tc = 1:
//     product[2*p1_width-1:0]     = a[p1_width-1:0] * b[p1_width-1:0]
//     product[2*width-1:2*p1_width] = a[width-1:p1_width] * b[width-1:p1_width]
//   (the placement of the two parts in product is library-defined).
// Architecture: one full and two part multipliers, selected by dplx.
module DW_mult_dx #(parameter width = 16, parameter p1_width = 8) (
  input  [width-1:0]   a,
  input  [width-1:0]   b,
  input                tc,
  input                dplx,
  output [2*width-1:0] product
);
  localparam integer P1 = p1_width;
  localparam integer P2 = width - p1_width;
  wire [2*width-1:0] pf;
  wire [2*P1-1:0]    pl;
  wire [2*P2-1:0]    ph;
  DW02_mult #(width, width) u_full (.A(a), .B(b), .TC(tc), .PRODUCT(pf));
  DW02_mult #(P1, P1) u_lo (.A(a[P1-1:0]), .B(b[P1-1:0]), .TC(tc), .PRODUCT(pl));
  DW02_mult #(P2, P2) u_hi (.A(a[width-1:P1]), .B(b[width-1:P1]), .TC(tc), .PRODUCT(ph));
  assign product = dplx ? {ph, pl} : pf;
endmodule
