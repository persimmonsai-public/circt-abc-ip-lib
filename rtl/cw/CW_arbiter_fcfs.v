// CW_arbiter_fcfs -- ChipWare-compatible interface over DW_arb_fcfs.
// Hand-written, not generated: the public CW_arbiter_fcfs interface
// (chisel-chipware) has no init_n / enable ports, so they are tied off
// here (init_n = 1, enable = 1), which rtl/cw/gen_cw.py's table cannot express.
module CW_arbiter_fcfs #(
  parameter n = 4,
  parameter park_mode = 1,
  parameter park_index = 0,
  parameter output_mode = 1
) (
  input  clk,
  input  rst_n,
  input  [n-1:0] request,
  input  [n-1:0] lock,
  input  [n-1:0] mask,
  output parked,
  output granted,
  output locked,
  output [n-1:0] grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index
);
  DW_arb_fcfs #(.n(n), .park_mode(park_mode), .park_index(park_index), .output_mode(output_mode)) u_dw_arb_fcfs (
    .clk(clk),
    .rst_n(rst_n),
    .init_n(1'b1),
    .enable(1'b1),
    .request(request),
    .lock(lock),
    .mask(mask),
    .parked(parked),
    .granted(granted),
    .locked(locked),
    .grant(grant),
    .grant_index(grant_index)
  );
endmodule
