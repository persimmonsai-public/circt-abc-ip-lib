// Formal harness: DW_pl_reg with its port-level properties.
module DW_pl_reg_fv #(parameter width = 8, parameter in_reg = 0, parameter stages = 4,
                      parameter out_reg = 0, parameter rst_mode = 0) (
  input clk, rst_n, input [stages-2+in_reg+out_reg:0] enable, input [width-1:0] data_in);
  wire [width-1:0] data_out;
  DW_pl_reg #(width, in_reg, stages, out_reg, rst_mode) dut (
    .clk(clk), .rst_n(rst_n), .enable(enable), .data_in(data_in), .data_out(data_out));
  DW_pl_reg_props #(width, in_reg, stages, out_reg, rst_mode) props (
    .clk(clk), .rst_n(rst_n), .enable(enable), .data_in(data_in), .data_out(data_out));
endmodule
