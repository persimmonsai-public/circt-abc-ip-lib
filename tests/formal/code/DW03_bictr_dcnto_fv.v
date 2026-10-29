// Formal harness: DW03_bictr_dcnto with its port-level properties.
module DW03_bictr_dcnto_fv #(parameter width = 8) (
  input [width-1:0] data, count_to, input up_dn, load, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_bictr_dcnto #(width) dut (.data(data), .count_to(count_to), .up_dn(up_dn), .load(load),
    .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_bictr_dcnto_props #(width) props (.data(data), .count_to(count_to), .up_dn(up_dn),
    .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
