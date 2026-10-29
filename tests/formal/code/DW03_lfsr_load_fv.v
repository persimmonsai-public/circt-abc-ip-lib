// Formal harness: DW03_lfsr_load with its port-level properties.
module DW03_lfsr_load_fv #(parameter width = 8) (
  input [width-1:0] data, input load, cen, clk, reset);
  wire [width-1:0] count;
  DW03_lfsr_load #(width) dut (.data(data), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count));
  DW03_lfsr_load_props #(width) props (.data(data), .load(load), .cen(cen), .clk(clk), .reset(reset), .count(count));
endmodule
