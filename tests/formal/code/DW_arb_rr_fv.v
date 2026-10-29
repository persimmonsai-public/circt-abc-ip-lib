// Formal harness: DW_arb_rr with its port-level properties.
module DW_arb_rr_fv #(parameter n = 4, parameter output_mode = 1, parameter index_mode = 0) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, mask);
  wire granted; wire [n-1:0] grant;
  wire [$clog2(n + (index_mode % 2))-1:0] grant_index;
  DW_arb_rr #(n, output_mode, index_mode) dut (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable), .request(request),
    .mask(mask), .granted(granted), .grant(grant), .grant_index(grant_index));
  DW_arb_rr_props #(n, output_mode, index_mode) props (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable), .request(request),
    .mask(mask), .granted(granted), .grant(grant), .grant_index(grant_index));
endmodule
