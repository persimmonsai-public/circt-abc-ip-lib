// DW02_multp -- partial-product multiplier.
//   out0 + out1 == a * b (mod 2^out_width), the product sign-extended to
//   out_width when tc = 1. The split between out0 and out1 is
//   implementation defined (here: carry-save reduction of the partial
//   products). verif_en is accepted and ignored.
module DW02_multp #(parameter a_width = 8, parameter b_width = 8,
                    parameter out_width = 18, parameter verif_en = 2) (
  input  [a_width-1:0]   a,
  input  [b_width-1:0]   b,
  input                  tc,
  output [out_width-1:0] out0,
  output [out_width-1:0] out1
);
  localparam integer W = out_width;
  wire [W-1:0] ax = {{(W-a_width){tc & a[a_width-1]}}, a};
  // b's partial products: row j = (a << j) when b[j]; the sign bit's row is
  // negated in signed mode (b = -b[n-1]*2^(n-1) + rest).
  wire [W-1:0] pp [0:b_width-1];
  genvar j;
  generate
    for (j = 0; j < b_width; j = j + 1) begin : g_pp
      if (j == b_width - 1) begin : g_msb
        wire [W-1:0] row = b[j] ? (ax << j) : {W{1'b0}};
        assign pp[j] = tc ? (~row + 1'b1) : row;
      end else begin : g_row
        assign pp[j] = b[j] ? (ax << j) : {W{1'b0}};
      end
    end
  endgenerate
  wire [W-1:0] s [0:b_width-1];
  wire [W-1:0] c [0:b_width-1];
  assign s[0] = pp[0];
  assign c[0] = {W{1'b0}};
  generate
    for (j = 1; j < b_width; j = j + 1) begin : g_csa
      wire [W-1:0] maj = (s[j-1] & c[j-1]) | (s[j-1] & pp[j]) | (c[j-1] & pp[j]);
      assign s[j] = s[j-1] ^ c[j-1] ^ pp[j];
      assign c[j] = maj << 1;
    end
  endgenerate
  assign out0 = s[b_width-1];
  assign out1 = c[b_width-1];
endmodule
