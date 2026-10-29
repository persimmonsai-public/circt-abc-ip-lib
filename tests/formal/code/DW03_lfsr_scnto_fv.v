// Formal harness: DW03_lfsr_scnto with its port-level properties.
module DW03_lfsr_scnto_fv #(parameter width = 8, parameter count_to = 8) (
  input [width-1:0] data, input load, cen, clk, reset);
  wire [width-1:0] count; wire tercnt;
  DW03_lfsr_scnto #(width, count_to) dut (.data(data), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
  DW03_lfsr_scnto_props #(width, count_to) props (.data(data), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count), .tercnt(tercnt));
endmodule
