// Port-level properties of DW_bc_7 (flow/formal.py), from the contract in
// rtl/dw/DW_bc_7.v's header, doc/families/jtag.md ("Library-defined behaviour",
// rows "DW_bc_* common" and "DW_bc_7") and doc/ip/DW_bc_7.md; not from the
// implementation. Runs with `multiclock on` on the formal global clock
// ($global_clock). capture_clk and update_clk are free, unrelated
// clocks and every input may change on every step (no stability is
// assumed: a flop samples the value its inputs had in the step before its
// edge). A register changes in the step of its clock edge, computed from
// the previous step's inputs, so the expected values are built from the
// previous step's ports (p_*). There is no reset:
// the flops start unknown; the capture/shift flop is checked relative to its
// own previous value (so), and the update flop is tracked by a ghost copy once
// it has been loaded, and only checked to hold before that.
//   C1 [DW_bc_* common] on a rising capture_clk edge while capture_en = 0, so
//      becomes si (shift_dr = 1) or the capture value (shift_dr = 0)
//   C2 [DW_bc_* common] otherwise (no edge, or capture_en = 1) so holds
//   S  [DW_bc_7] capture value: (control_out ? output_data : pin_input)
//   U1 [DW_bc_* common] on a rising update_clk edge while update_en = 1 the update
//      flop loads the capture/shift flop (its value before a simultaneous
//      capture edge); otherwise it holds
//   O  [DW_bc_7] data_out = mode1 ? update : output_data
//   O  [DW_bc_7] ic_input = mode2 ? update : pin_input
//   U2 before the update flop is first loaded its value is unknown, but it
//      holds: an output showing it does not change without an update
module DW_bc_7_props (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode1, mode2, si,
        pin_input, control_out, output_data, ic_input, data_out, so
);
  reg init = 1'b1;
  // previous step
  reg p_capture_clk, p_update_clk, p_capture_en, p_update_en, p_shift_dr, p_mode1,
      p_mode2, p_si, p_pin_input, p_control_out, p_output_data, p_ic_input,
      p_data_out, p_so;
  wire cedge = !init && !p_capture_clk && capture_clk;   // rising capture_clk now
  wire uedge = !init && !p_update_clk && update_clk;     // rising update_clk now
  wire capv = p_shift_dr ? p_si : (p_control_out ? p_output_data : p_pin_input);   // C1, S
  reg  gupd;                  // ghost update flop, valid once uknown
  reg  uknown = 1'b0;
  wire uload = uedge && p_update_en;                    // U1
  wire upd_now = uload ? p_so : gupd;
  wire uknown_now = uknown || uload;

  always @($global_clock) begin
    init <= 1'b0;
    p_capture_clk <= capture_clk;
    p_update_clk <= update_clk;
    p_capture_en <= capture_en;
    p_update_en <= update_en;
    p_shift_dr <= shift_dr;
    p_mode1 <= mode1;
    p_mode2 <= mode2;
    p_si <= si;
    p_pin_input <= pin_input;
    p_control_out <= control_out;
    p_output_data <= output_data;
    p_ic_input <= ic_input;
    p_data_out <= data_out;
    p_so <= so;
    gupd <= upd_now;
    uknown <= uknown_now;
  end

  always @($global_clock) begin
    if (!init) begin
      if (cedge && !p_capture_en) assert(so == capv);       // C1, S
      else assert(so == p_so);                               // C2
    end
    if (!mode1) assert(data_out == output_data);   // O
    else if (uknown_now) assert(data_out == upd_now);   // O, U1
    else if (!init && p_mode1 && !uload) assert(data_out == p_data_out);   // U2
    if (!mode2) assert(ic_input == pin_input);   // O
    else if (uknown_now) assert(ic_input == upd_now);   // O, U1
    else if (!init && p_mode2 && !uload) assert(ic_input == p_ic_input);   // U2
    // reachability
    cover(cedge && !p_capture_en && !p_shift_dr && so != p_so);   // capture changes so
    cover(cedge && !p_capture_en && p_shift_dr && so != p_so);    // shift changes so
    cover(cedge && p_capture_en && capv != p_so);                 // capture_en = 1 blocks
    cover(uload && mode1 && data_out != output_data && upd_now != gupd && uknown);   // update shown
    cover(uedge && !p_update_en && uknown && p_so != gupd);        // update_en = 0 blocks
    cover(cedge && !p_capture_en && uload && so != p_so && upd_now == p_so);   // both edges
    cover(cedge && !p_capture_en && !p_shift_dr && p_control_out && p_output_data != p_pin_input && so != p_so);
    cover(cedge && !p_capture_en && !p_shift_dr && !p_control_out && p_output_data != p_pin_input && so != p_so);
    cover(uknown_now && mode1 && !mode2 && ic_input != data_out);
  end
endmodule
