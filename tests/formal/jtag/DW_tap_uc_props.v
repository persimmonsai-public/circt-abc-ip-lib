// Port-level properties of DW_tap_uc (flow/formal.py), from IEEE 1149.1
// and the contract in rtl/dw/DW_tap_uc.v / cip_tap.v (headers),
// doc/families/jtag.md ("Library-defined behaviour", the DW_tap / DW_tap_uc
// rows) and doc/ip/DW_tap_uc.md; not from the implementation.
// Runs with `multiclock on` on the formal global clock ($global_clock): tck
// is assumed to toggle on every global step (the TAP has rising- and
// falling-edge registers). A register changes in the step of its clock edge,
// computed from the previous step's inputs, so the ghost state advances in
// the step before each rising edge (tck low). trst_n is assumed to change
// only while tck is high, so a reset never lands on an edge. Every other
// input is free on every step.
//   S1 [state machine, tap_state row] tap_state is one-hot and follows the
//      IEEE 1149.1 state table on every rising tck edge; trst_n forces
//      Test-Logic-Reset
//   S2 [IEEE 1149.1] five rising edges with tms = 1 reach Test-Logic-Reset
//      from any state
//   I1 [instruction register row] Shift-IR shifts out the captured
//      instruction LSB first: 1, then 0 (the standard's fixed 01)
//   I2 [instruction register row; opcodes row: IDCODE = idcode_opcode]
//      `instructions` changes only on a falling edge in Update-IR (to the
//      shifted value) or in Test-Logic-Reset (to IDCODE = idcode_opcode when
//      id = 1, else BYPASS = all ones)
//   I3 [instruction register row] the instruction loaded in Update-IR is the
//      last width bits shifted in on tdi (tdi enters at the MSB)
//   D1 [tdo row] tdo_en changes only on falling edges, = state is Shift-IR /
//      Shift-DR
//   D2 [data register selection row] bypass_sel or BYPASS, or IDCODE with
//      id = 0, selects the 1-bit bypass register: it captures 0 in Capture-DR
//      and loads tdi in Shift-DR (tracked while selected at those edges), and
//      tdo in Shift-DR is its value
//   D3 [data register selection row] with neither bypass nor the
//      identification register selected, tdo in Shift-DR is `so`
//   ID [data register selection, identification value rows; DW_tap_uc.v
//      header] with id = 1 and bypass not selected, IDCODE or device_id_sel
//      selects the 32-bit identification register; Capture-DR loads
//      user_code_val when user_code_sel = 1, else {ver_sel ? ver : version,
//      part_num_sel ? part_num : part, mnfr_id_sel ? mnfr_id : man_num, 1}
//      (the ports sampled at the Capture-DR edge), and Shift-DR shifts it out
//      on tdo LSB first with tdi entering at bit 31. Tracked by a 32-bit
//      ghost copy while the register stays selected from Capture-DR on.
//   C  [DR control row] shift_dr = Shift-DR; clock_dr = tck, held high
//      outside Capture-DR / Shift-DR; update_dr = Update-DR while tck is low;
//      sync_capture_en = Capture-DR; sync_update_dr = Update-DR
module DW_tap_uc_props #(parameter width = 2, parameter id = 0, parameter idcode_opcode = 1,
                         parameter version = 0, parameter part = 0, parameter man_num = 0,
                         parameter sync_mode = 0, parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  input device_id_sel, user_code_sel, input [31:0] user_code_val,
  input [3:0] ver, input ver_sel, input [15:0] part_num, input part_num_sel,
  input [10:0] mnfr_id, input mnfr_id_sel,
  input clock_dr, shift_dr, update_dr, tdo, tdo_en, input [15:0] tap_state,
  input [width-1:0] instructions, input sync_capture_en, sync_update_dr
);
  // IEEE 1149.1 example state codes (the tap_state bit positions)
  localparam [3:0] EX2DR = 0, EX1DR = 1, SHDR = 2, PSDR = 3, SELIR = 4, UPDR = 5,
                   CAPDR = 6, SELDR = 7, EX2IR = 8, EX1IR = 9, SHIR = 10, PSIR = 11,
                   RTI = 12, UPIR = 13, CAPIR = 14, TLR = 15;
  function [3:0] nxt(input [3:0] s, input t);
    case (s)
      TLR:   nxt = t ? TLR   : RTI;     RTI:   nxt = t ? SELDR : RTI;
      SELDR: nxt = t ? SELIR : CAPDR;   CAPDR: nxt = t ? EX1DR : SHDR;
      SHDR:  nxt = t ? EX1DR : SHDR;    EX1DR: nxt = t ? UPDR  : PSDR;
      PSDR:  nxt = t ? EX2DR : PSDR;    EX2DR: nxt = t ? UPDR  : SHDR;
      UPDR:  nxt = t ? SELDR : RTI;     SELIR: nxt = t ? TLR   : CAPIR;
      CAPIR: nxt = t ? EX1IR : SHIR;    SHIR:  nxt = t ? EX1IR : SHIR;
      EX1IR: nxt = t ? UPIR  : PSIR;    PSIR:  nxt = t ? EX2IR : PSIR;
      EX2IR: nxt = t ? UPIR  : SHIR;    default: nxt = t ? SELDR : RTI;   // UPIR
    endcase
  endfunction
  localparam [width-1:0] BYPASS = {width{1'b1}};
  localparam [width-1:0] IDCODE = idcode_opcode;
  localparam [width-1:0] RST_IR = id ? IDCODE : BYPASS;
  localparam [3:0]  VER = version;
  localparam [15:0] PRT = part;
  localparam [10:0] MAN = man_num;

  reg        init = 1'b1;
  reg        ptck = 1'b0;            // tck at the previous global step
  reg  [3:0] gs = TLR;               // ghost state
  reg  [2:0] ones = 0;               // consecutive rising edges with tms = 1
  reg  [1:0] nsh = 0;                // bits shifted out of the IR since Capture-IR
  reg  [width-1:0] gir = 0;          // last width tdi bits shifted in Shift-IR
  reg  [7:0] nir = 0;                // tdi bits shifted in since Capture-IR (saturating)
  reg        gb = 0, gbv = 0;        // ghost bypass register, valid while selected
  reg        gcap = 0;               // the last rising edge was in Capture-DR
  reg  [31:0] gid = 0;               // ghost identification register
  reg        gidv = 0;               // gid valid: selected since Capture-DR
  reg  [width-1:0] pins;             // instructions at the previous step
  reg        pbyp = 0, pid = 0;      // selections at the previous step
  wire fall = !tck && ptck;          // this step is a falling edge
  wire pre_rise = !tck;              // the next step is a rising edge
  wire sel_byp = bypass_sel || instructions == BYPASS || (!id && instructions == IDCODE);
  wire sel_id  = !sel_byp && id && (instructions == IDCODE || device_id_sel);
  wire [31:0] idv = user_code_sel ? user_code_val
                  : {ver_sel ? ver : VER, part_num_sel ? part_num : PRT,
                     mnfr_id_sel ? mnfr_id : MAN, 1'b1};

  always @($global_clock) begin
    init <= 1'b0;
    ptck <= tck;
    pins <= instructions;
    pbyp <= sel_byp;
    pid  <= sel_id;
    if (!trst_n) begin
      gs <= TLR; ones <= 0; nsh <= 0; gbv <= 0; gidv <= 0; nir <= 0;
    end else if (pre_rise) begin
      gs   <= nxt(gs, tms);
      ones <= tms ? (ones == 5 ? 5 : ones + 1) : 0;
      nsh  <= (gs == CAPIR) ? 0 : (gs == SHIR && nsh != 3) ? nsh + 1 : nsh;
      nir  <= (gs == CAPIR) ? 0 : (gs == SHIR && nir != 255) ? nir + 1 : nir;
      if (gs == SHIR) gir <= {tdi, gir[width-1:1]};
      gcap <= (gs == CAPDR);
      if (gs == CAPDR) begin gb <= 1'b0; gbv <= sel_byp; end
      else if (gs == SHDR) begin gb <= tdi; gbv <= sel_byp; end
      if (gs == CAPDR) begin gid <= idv; gidv <= sel_id; end
      else if (gs == SHDR) begin gid <= {tdi, gid[31:1]}; gidv <= gidv && sel_id; end
    end
  end

  always @($global_clock) begin
    if (!init) assume(tck != ptck);                  // tck toggles every step
    if (!init) assume(trst_n == $past(trst_n) || tck);
    if (init) assume(!trst_n && tck);
    if (!init && trst_n) begin
      assert(tap_state == (16'd1 << gs));            // S1 (one-hot, table)
      if (ones == 5) assert(gs == TLR);              // S2
      assert(shift_dr == (gs == SHDR));              // C
      assert(sync_capture_en == (gs == CAPDR));
      assert(sync_update_dr == (gs == UPDR));
      assert(update_dr == (!tck && gs == UPDR));
      assert(clock_dr == (tck || !(gs == CAPDR || gs == SHDR)));
      if (!fall) assert(instructions == pins || !$past(trst_n));   // I2: falling edges only
      if (fall && gs != UPIR && gs != TLR) assert(instructions == pins);
      if (fall && gs == TLR) assert(instructions == RST_IR);
      if (fall && gs == UPIR && nir >= width) assert(instructions == gir);   // I3
      if (!fall) assert(tdo_en == $past(tdo_en) || !$past(trst_n));   // D1
      if (fall) assert(tdo_en == (gs == SHIR || gs == SHDR));
      if (fall && gs == SHIR && nsh == 0) assert(tdo == 1'b1);     // I1
      if (fall && gs == SHIR && nsh == 1 && width > 1) assert(tdo == 1'b0);
      if (fall && gs == SHDR && gbv && pbyp) assert(tdo == gb);                  // D2
      if (fall && gs == SHDR && gidv && pid) assert(tdo == gid[0]);              // ID
      if (fall && gs == SHDR && !pbyp && !pid) assert(tdo == $past(so));         // D3
    end
    // reachability
    cover(trst_n && fall && gs == UPIR && instructions != pins);
    cover(trst_n && fall && gs == SHDR && gbv && pbyp && tdo);
    cover(trst_n && gs == PSIR);
    cover(trst_n && fall && gs == SHDR && !pbyp && !pid && tdo);
    if (id) begin
      // a user code with LSB 0 (the composed value always ends in 1) on tdo
      cover(trst_n && fall && gs == SHDR && gidv && pid && gcap && tdo == 1'b0);
      cover(trst_n && fall && gs == SHDR && gidv && pid && instructions != IDCODE);   // device_id_sel
      cover(trst_n && fall && gs == SHDR && gidv && pid && gid[31:28] != VER);
    end
  end
endmodule
