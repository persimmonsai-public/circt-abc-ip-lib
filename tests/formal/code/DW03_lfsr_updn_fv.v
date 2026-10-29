// Formal harness: DW03_lfsr_updn with its port-level properties.
module DW03_lfsr_updn_fv #(parameter width = 8) (
  input updn, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_lfsr_updn #(width) dut (.updn(updn), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_lfsr_updn_props #(width) props (.updn(updn), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
