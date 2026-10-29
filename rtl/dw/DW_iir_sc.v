// DW_iir_sc -- second-order IIR filter with constant (parameter)
// coefficients. Behaviour: cip_iir.v (direct form II; fixed-point formats,
// rounding by floor, clamping, saturation_mode, out_reg, enable). rst_n is
// synchronous (the ChipWare table says so for this block), as is init_n.
module DW_iir_sc #(parameter data_in_width = 4, parameter data_out_width = 6,
                   parameter frac_data_out_width = 0, parameter feedback_width = 8,
                   parameter max_coef_width = 4, parameter frac_coef_width = 0,
                   parameter saturation_mode = 1, parameter out_reg = 1,
                   parameter A1_coef = -2, parameter A2_coef = 3, parameter B0_coef = 5,
                   parameter B1_coef = -6, parameter B2_coef = -2) (
  input                       clk,
  input                       rst_n,
  input                       init_n,
  input                       enable,
  input  [data_in_width-1:0]  data_in,
  output [data_out_width-1:0] data_out,
  output                      saturation
);
  localparam [max_coef_width-1:0] A1 = A1_coef, A2 = A2_coef;
  localparam [max_coef_width-1:0] B0 = B0_coef, B1 = B1_coef, B2 = B2_coef;
  cip_iir #(data_in_width, data_out_width, frac_data_out_width, feedback_width,
            max_coef_width, frac_coef_width, saturation_mode, out_reg, 1) u_iir (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable),
    .A1_coef(A1), .A2_coef(A2), .B0_coef(B0), .B1_coef(B1), .B2_coef(B2),
    .data_in(data_in), .data_out(data_out), .saturation(saturation));
endmodule
