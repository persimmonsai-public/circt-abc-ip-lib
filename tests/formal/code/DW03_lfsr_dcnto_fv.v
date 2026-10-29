// Formal harness: DW03_lfsr_dcnto with its port-level properties.
module DW03_lfsr_dcnto_fv #(parameter width = 8) (
  input [width-1:0] data, count_to, input load, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_lfsr_dcnto #(width) dut (.data(data), .count_to(count_to), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_lfsr_dcnto_props #(width) props (.data(data), .count_to(count_to), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
