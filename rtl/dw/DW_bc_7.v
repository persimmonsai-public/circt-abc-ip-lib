// DW_bc_7 -- IEEE 1149.1 boundary-scan cell type BC_7:
//   bidirectional cell: captures output_data while the pin is driven
//   (control_out = 1), pin_input otherwise; data_out = mode1 ? update flop :
//   output_data; ic_input = mode2 ? update flop : pin_input.
// Common to the DW_bc_* cells: the capture/shift flop (so) loads on the
// rising edge of capture_clk while capture_en = 0 (active low): si when
// shift_dr = 1, the capture value otherwise.
// The update flop loads the capture/shift flop on the rising edge of
// update_clk while update_en = 1.
// No reset (the interface has none).
module DW_bc_7 (
  input  capture_clk,
  input  update_clk,
  input  capture_en,
  input  update_en,
  input  shift_dr,
  input  mode1,
  input  mode2,
  input  si,
  input  pin_input,
  input  control_out,
  input  output_data,
  output ic_input,
  output data_out,
  output so
);
  reg cap;
  reg upd;
  always @(posedge capture_clk)
    if (!capture_en) cap <= shift_dr ? si : (control_out ? output_data : pin_input);
  always @(posedge update_clk)
    if (update_en) upd <= cap;
  assign data_out = mode1 ? upd : output_data;
  assign ic_input = mode2 ? upd : pin_input;
  assign so = cap;
endmodule
