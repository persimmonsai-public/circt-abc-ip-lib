// Formal harness: DW03_bictr_scnto with its port-level properties.
module DW03_bictr_scnto_fv #(parameter width = 8, parameter count_to = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_bictr_scnto #(width, count_to) dut (.data(data), .up_dn(up_dn), .load(load), .cen(cen),
    .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_bictr_scnto_props #(width, count_to) props (.data(data), .up_dn(up_dn), .load(load),
    .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
