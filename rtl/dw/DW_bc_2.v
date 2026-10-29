// DW_bc_2 -- IEEE 1149.1 boundary-scan cell type BC_2:
//   output/control cell that captures its own data_out (after the mode mux);
//   data_out = mode ? update flop : data_in.
// Common to the DW_bc_* cells: the capture/shift flop (so) loads on the
// rising edge of capture_clk while capture_en = 0 (active low): si when
// shift_dr = 1, the capture value otherwise.
// The update flop loads the capture/shift flop on the rising edge of
// update_clk while update_en = 1.
// No reset (the interface has none).
module DW_bc_2 (
  input  capture_clk,
  input  update_clk,
  input  capture_en,
  input  update_en,
  input  shift_dr,
  input  mode,
  input  si,
  input  data_in,
  output data_out,
  output so
);
  reg cap;
  reg upd;
  always @(posedge capture_clk)
    if (!capture_en) cap <= shift_dr ? si : (data_out);
  always @(posedge update_clk)
    if (update_en) upd <= cap;
  assign data_out = mode ? upd : data_in;
  assign so = cap;
endmodule
