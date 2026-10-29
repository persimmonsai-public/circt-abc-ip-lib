// DW_bc_3 -- IEEE 1149.1 boundary-scan cell type BC_3:
//   input cell without an update stage: captures data_in; data_out = mode ?
//   capture/shift flop : data_in.
// Common to the DW_bc_* cells: the capture/shift flop (so) loads on the
// rising edge of capture_clk while capture_en = 0 (active low): si when
// shift_dr = 1, the capture value otherwise.
// No reset (the interface has none).
module DW_bc_3 (
  input  capture_clk,
  input  capture_en,
  input  shift_dr,
  input  mode,
  input  si,
  input  data_in,
  output data_out,
  output so
);
  reg cap;
  always @(posedge capture_clk)
    if (!capture_en) cap <= shift_dr ? si : (data_in);
  assign data_out = mode ? cap : data_in;
  assign so = cap;
endmodule
