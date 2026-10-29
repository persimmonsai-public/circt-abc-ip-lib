// Formal harness: DW_cntr_gray with its port-level properties.
module DW_cntr_gray_fv #(parameter width = 8) (
  input clk, rst_n, init_n, load_n, input [width-1:0] data, input cen);
  wire [width-1:0] count;
  DW_cntr_gray #(width) dut (.clk(clk), .rst_n(rst_n), .init_n(init_n), .load_n(load_n),
    .data(data), .cen(cen), .count(count));
  DW_cntr_gray_props #(width) props (.clk(clk), .rst_n(rst_n), .init_n(init_n),
    .load_n(load_n), .data(data), .cen(cen), .count(count));
endmodule
