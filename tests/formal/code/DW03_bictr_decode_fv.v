// Formal harness: DW03_bictr_decode with its port-level properties.
module DW03_bictr_decode_fv #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset);
  wire [(1<<width)-1:0] count_dec; wire tercnt;
  DW03_bictr_decode #(width) dut (.data(data), .up_dn(up_dn), .load(load), .cen(cen),
    .clk(clk), .reset(reset), .count_dec(count_dec), .tercnt(tercnt));
  DW03_bictr_decode_props #(width) props (.data(data), .up_dn(up_dn), .load(load), .cen(cen),
    .clk(clk), .reset(reset), .count_dec(count_dec), .tercnt(tercnt));
endmodule
