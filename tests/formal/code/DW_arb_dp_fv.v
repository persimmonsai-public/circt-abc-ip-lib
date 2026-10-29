// Formal harness: DW_arb_dp with its port-level properties.
module DW_arb_dp_fv #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                      parameter output_mode = 1) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, input [n*((n > 1) ? $clog2(n) : 1)-1:0] prior,
  input [n-1:0] lock, mask);
  wire parked, granted, locked; wire [n-1:0] grant;
  wire [((n > 1) ? $clog2(n) : 1)-1:0] grant_index;
  DW_arb_dp #(.n(n), .park_mode(park_mode), .park_index(park_index), .output_mode(output_mode)) dut (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable), .request(request), .prior(prior),
    .lock(lock), .mask(mask), .parked(parked), .granted(granted), .locked(locked),
    .grant(grant), .grant_index(grant_index));
  DW_arb_dp_props #(.n(n), .park_mode(park_mode), .park_index(park_index), .output_mode(output_mode)) props (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .enable(enable), .request(request), .prior(prior),
    .lock(lock), .mask(mask), .parked(parked), .granted(granted), .locked(locked),
    .grant(grant), .grant_index(grant_index));
endmodule
