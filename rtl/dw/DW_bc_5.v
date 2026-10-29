// DW_bc_5 -- IEEE 1149.1 boundary-scan cell type BC_5:
//   combined input/control cell: captures data_out while intest = 1 (the
//   update stage's value when mode = 1), data_in otherwise; data_out = mode
//   ? update flop : data_in.
// Common to the DW_bc_* cells: the capture/shift flop (so) loads on the
// rising edge of capture_clk while capture_en = 0 (active low): si when
// shift_dr = 1, the capture value otherwise.
// The update flop loads the capture/shift flop on the rising edge of
// update_clk while update_en = 1.
// No reset (the interface has none).
module DW_bc_5 (
  input  capture_clk,
  input  update_clk,
  input  capture_en,
  input  update_en,
  input  shift_dr,
  input  mode,
  input  intest,
  input  si,
  input  data_in,
  output data_out,
  output so
);
  reg cap;
  reg upd;
  always @(posedge capture_clk)
    if (!capture_en) cap <= shift_dr ? si : (intest ? data_out : data_in);
  always @(posedge update_clk)
    if (update_en) upd <= cap;
  assign data_out = mode ? upd : data_in;
  assign so = cap;
endmodule
