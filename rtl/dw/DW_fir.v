// DW_fir -- FIR filter with a serially loaded coefficient chain.
//   Coefficients c[0..order-1]: at a clock edge with coef_shift_en = 1,
//   c[0] <= coef_in and c[k] <= c[k-1]; coef_out = c[order-1] (so several
//   filters can be chained). The coefficient shifted in first ends in
//   c[order-1] and weights the oldest sample.
//   Filtering, at every rising edge:
//     data_out <= init_acc_val + sum_{k=0}^{order-1} c[k] * x[k]
//   with x[0] = data_in now and x[k] = data_in k edges ago, the products
//   using the coefficients as they were before this edge. tc = 1: data
//   and coefficients are two's complement (products sign-extended), 0:
//   unsigned. The sum is mod 2^data_out_width.
//   rst_n: asynchronous, active low; clears the coefficients, the sample
//   delay line and data_out.
// Architecture: direct form, one multiplier per tap and a chain of adders in
// front of the output register (circt-abc does not retime by default).
module DW_fir #(parameter data_in_width = 8, parameter coef_width = 8,
                parameter data_out_width = 16, parameter order = 6) (
  input                       clk,
  input                       rst_n,
  input                       coef_shift_en,
  input                       tc,
  input  [data_in_width-1:0]  data_in,
  input  [coef_width-1:0]     coef_in,
  input  [data_out_width-1:0] init_acc_val,
  output [data_out_width-1:0] data_out,
  output [coef_width-1:0]     coef_out
);
  localparam integer DW = data_in_width, CW = coef_width, OW = data_out_width;
  localparam integer P  = DW + CW;
  localparam integer XW = (OW > P) ? OW : P;

  reg  [order*CW-1:0] c;                 // c[k] at c[k*CW +: CW]
  reg  [order*DW-1:0] xd;                // x[k] at xd[k*DW +: DW]; x[0] unused
  reg  [OW-1:0]       acc;
  wire [order*DW-1:0] x = {xd[order*DW-1:DW], data_in};

  // sum of the products, each extended to XW+1 bits
  wire [(order+1)*(XW+1)-1:0] part;
  assign part[XW:0] = {{(XW+1-OW){1'b0}}, init_acc_val};
  genvar k;
  generate
    for (k = 0; k < order; k = k + 1) begin : g_tap
      wire [P-1:0] p;
      DW02_mult #(DW, CW) u_m (.A(x[k*DW +: DW]), .B(c[k*CW +: CW]), .TC(tc), .PRODUCT(p));
      wire [XW:0] pe = {{(XW+1-P){tc & p[P-1]}}, p};
      assign part[(k+1)*(XW+1) +: XW+1] = part[k*(XW+1) +: XW+1] + pe;
    end
  endgenerate

  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      c <= {(order*CW){1'b0}}; xd <= {(order*DW){1'b0}}; acc <= {OW{1'b0}};
    end else begin
      if (coef_shift_en) c <= {c[(order-1)*CW-1:0], coef_in};
      xd  <= {x[(order-1)*DW-1:0], {DW{1'b0}}};
      acc <= part[order*(XW+1) +: OW];
    end
  assign data_out = acc;
  assign coef_out = c[(order-1)*CW +: CW];
endmodule
