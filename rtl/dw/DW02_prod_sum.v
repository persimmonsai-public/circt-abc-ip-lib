// DW02_prod_sum -- sum of products.
//   SUM = sum over i of A_i * B_i, where A_i = A[i*A_width +: A_width] and
//   B_i = B[i*B_width +: B_width]; TC = 1 treats every word as two's
//   complement. Each product is sign- (TC = 1) or zero-extended and the
//   total is taken mod 2^SUM_width.
module DW02_prod_sum #(parameter A_width = 5, parameter B_width = 5,
                       parameter num_inputs = 3, parameter SUM_width = 12) (
  input  [num_inputs*A_width-1:0] A,
  input  [num_inputs*B_width-1:0] B,
  input                           TC,
  output [SUM_width-1:0]          SUM
);
  localparam integer P  = A_width + B_width;
  localparam integer XW = (SUM_width > P) ? SUM_width : P;
  wire [num_inputs*P-1:0] prod;
  genvar g;
  generate
    for (g = 0; g < num_inputs; g = g + 1) begin : g_mult
      DW02_mult #(A_width, B_width) u_mult (
        .A(A[g*A_width +: A_width]), .B(B[g*B_width +: B_width]), .TC(TC),
        .PRODUCT(prod[g*P +: P]));
    end
  endgenerate
  reg [XW-1:0] s;
  integer i;
  always @* begin
    s = {XW{1'b0}};
    for (i = 0; i < num_inputs; i = i + 1)
      s = s + {{(XW-P+1){TC & prod[i*P+P-1]}}, prod[i*P +: P]};
  end
  assign SUM = s[SUM_width-1:0];
endmodule
