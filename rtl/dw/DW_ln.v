// DW_ln -- fixed-point natural logarithm: z = ln(a).
// Interface: Synopsys public template DW_ln_inst.v / _inst.vhd (parameters
// op_width, arch, err_range; ports a, z). The Verilog template's arch
// default is 1, the VHDL template's 0; this follows the Verilog one.
// Format (library-defined, doc/families/fxp.md): a is normalized, read as
// a / 2^(op_width-1) in [1, 2) with the MSB as the integer bit; the MSB is
// not read (an input with MSB 0 is taken as 1.a[op_width-2:0]).
// z = ln(a) in [0, ln 2) as an op_width-bit fraction, z / 2^op_width.
// Accuracy contract (library-defined): faithful, |z - ln(a) * 2^op_width| < 1
// (one ulp), and z = 0 for a = 1.0. Holds for every err_range (err_range = 2
// gets the err_range = 1 result). arch, err_range: accepted and ignored.
// 2 <= op_width <= 60.
module DW_ln #(parameter op_width = 8, parameter arch = 1, parameter err_range = 1) (
  input  [op_width-1:0] a,
  output [op_width-1:0] z
);
  cip_fx_logc #(.n(op_width), .KIND(1)) u_log (.a(a), .z(z));
endmodule
