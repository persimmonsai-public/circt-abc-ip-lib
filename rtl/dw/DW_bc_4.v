// DW_bc_4 -- IEEE 1149.1 boundary-scan cell type BC_4:
//   observe-only input cell: captures data_in; data_out = data_in.
// Common to the DW_bc_* cells: the capture/shift flop (so) loads on the
// rising edge of capture_clk while capture_en = 0 (active low): si when
// shift_dr = 1, the capture value otherwise.
// No reset (the interface has none).
module DW_bc_4 (
  input  capture_clk,
  input  capture_en,
  input  shift_dr,
  input  si,
  input  data_in,
  output so,
  output data_out
);
  reg cap;
  always @(posedge capture_clk)
    if (!capture_en) cap <= shift_dr ? si : (data_in);
  assign data_out = data_in;
  assign so = cap;
endmodule
