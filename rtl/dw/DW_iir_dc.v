// DW_iir_dc -- second-order IIR filter with dynamic (port) coefficients.
// Behaviour: cip_iir.v (direct form II; fixed-point formats, rounding by
// floor, clamping, saturation_mode, out_reg, enable). rst_n is
// asynchronous (the ChipWare table), init_n synchronous.
module DW_iir_dc #(parameter data_in_width = 8, parameter data_out_width = 16,
                   parameter frac_data_out_width = 4, parameter feedback_width = 12,
                   parameter max_coef_width = 8, parameter frac_coef_width = 4,
                   parameter saturation_mode = 0, parameter out_reg = 1) (
  input                       clk,
  input                       rst_n,
  input                       init_n,
  input                       enable,
  input  [max_coef_width-1:0] A1_coef,
  input  [max_coef_width-1:0] A2_coef,
  input  [max_coef_width-1:0] B0_coef,
  input  [max_coef_width-1:0] B1_coef,
  input  [max_coef_width-1:0] B2_coef,
  input  [data_in_width-1:0]  data_in,
  output [data_out_width-1:0] data_out,
  output                      saturation
);
  cip_iir #(data_in_width, data_out_width, frac_data_out_width, feedback_width,
            max_coef_width, frac_coef_width, saturation_mode, out_reg, 0) u_iir (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable),
    .A1_coef(A1_coef), .A2_coef(A2_coef), .B0_coef(B0_coef), .B1_coef(B1_coef),
    .B2_coef(B2_coef), .data_in(data_in), .data_out(data_out), .saturation(saturation));
endmodule
