// Port-level properties of DW_bc_3 (flow/formal.py), from the contract in
// rtl/dw/DW_bc_3.v's header, doc/families/jtag.md ("Library-defined behaviour",
// rows "DW_bc_* common" and "DW_bc_3") and doc/ip/DW_bc_3.md; not from the
// implementation. Runs with `multiclock on` on the formal global clock
// ($global_clock). capture_clk is a free
// clock and every input may change on every step (no stability is
// assumed: a flop samples the value its inputs had in the step before its
// edge). A register changes in the step of its clock edge, computed from
// the previous step's inputs, so the expected values are built from the
// previous step's ports (p_*). There is no reset:
// the flops start unknown; the capture/shift flop is checked relative to its
// own previous value (so), and there is no update flop.
//   C1 [DW_bc_* common] on a rising capture_clk edge while capture_en = 0, so
//      becomes si (shift_dr = 1) or the capture value (shift_dr = 0)
//   C2 [DW_bc_* common] otherwise (no edge, or capture_en = 1) so holds
//   S  [DW_bc_3] capture value: data_in
//   O  [DW_bc_3] data_out = mode ? so : data_in
module DW_bc_3_props (
  input capture_clk, capture_en, shift_dr, mode, si, data_in, data_out, so
);
  reg init = 1'b1;
  // previous step
  reg p_capture_clk, p_capture_en, p_shift_dr, p_mode, p_si, p_data_in, p_data_out,
      p_so;
  wire cedge = !init && !p_capture_clk && capture_clk;   // rising capture_clk now
  wire capv = p_shift_dr ? p_si : p_data_in;   // C1, S

  always @($global_clock) begin
    init <= 1'b0;
    p_capture_clk <= capture_clk;
    p_capture_en <= capture_en;
    p_shift_dr <= shift_dr;
    p_mode <= mode;
    p_si <= si;
    p_data_in <= data_in;
    p_data_out <= data_out;
    p_so <= so;
  end

  always @($global_clock) begin
    if (!init) begin
      if (cedge && !p_capture_en) assert(so == capv);       // C1, S
      else assert(so == p_so);                               // C2
    end
    assert(data_out == (mode ? so : data_in));   // O
    // reachability
    cover(cedge && !p_capture_en && !p_shift_dr && so != p_so);   // capture changes so
    cover(cedge && !p_capture_en && p_shift_dr && so != p_so);    // shift changes so
    cover(cedge && p_capture_en && capv != p_so);                 // capture_en = 1 blocks
    cover(mode && data_out != data_in);
  end
endmodule
