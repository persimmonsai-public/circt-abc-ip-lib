// Formal harness: DW03_updn_ctr with its port-level properties.
module DW03_updn_ctr_fv #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_updn_ctr #(width) dut (.data(data), .up_dn(up_dn), .load(load), .cen(cen),
    .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_updn_ctr_props #(width) props (.data(data), .up_dn(up_dn), .load(load), .cen(cen),
    .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
