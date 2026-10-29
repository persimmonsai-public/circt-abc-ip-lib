// Port-level properties of DW_tap (flow/formal.py), from IEEE 1149.1
// and the contract in rtl/dw/cip_tap.v / DW_tap.v and doc/families/jtag.md.
// Runs with `multiclock on` on the formal global clock ($global_clock):
// tck is assumed to toggle on every global step (the TAP has rising- and
// falling-edge registers). A register changes in the step of its clock
// edge, computed from the previous step's inputs, so the ghost state
// advances in the step before each rising edge (tck low). trst_n is assumed
// to change only while tck is high, so a reset never lands on an edge.
//   S1 tap_state is one-hot and follows the IEEE 1149.1 state table on
//      every rising tck edge; trst_n forces Test-Logic-Reset
//   S2 five rising edges with tms = 1 reach Test-Logic-Reset from any state
//   I1 Shift-IR shifts out the captured instruction LSB first: 1, then 0
//      (the 01 the standard fixes in the two LSBs)
//   I2 `instructions` changes only on a falling edge in Update-IR (to the
//      shifted value) or in Test-Logic-Reset (to IDCODE / BYPASS)
//   D1 tdo_en changes only on falling edges, = state is Shift-IR / Shift-DR
//   D2 the bypass register: with bypass selected, tdo in Shift-DR is the tdi
//      of the previous rising edge (a one-bit delay)
//   X  extest / samp_load decode the instruction (all zeros / 2)
module DW_tap_props #(parameter width = 2, parameter id = 0, parameter version = 0,
                      parameter part = 0, parameter man_num = 0, parameter sync_mode = 0,
                      parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  input clock_dr, shift_dr, update_dr, tdo, tdo_en, input [15:0] tap_state,
  input extest, samp_load, input [width-1:0] instructions,
  input sync_capture_en, sync_update_dr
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
  localparam [width-1:0] IDCODE = 1;
  localparam [width-1:0] RST_IR = id ? IDCODE : BYPASS;

  reg        init = 1'b1;
  reg        ptck = 1'b0;            // tck at the previous global step
  reg  [3:0] gs = TLR;               // ghost state
  reg  [2:0] ones = 0;               // consecutive rising edges with tms = 1
  reg  [1:0] nsh = 0;                // bits shifted out of the IR since Capture-IR
  reg        gtdi = 0, gvalid = 0;   // tdi of the last rising edge in Shift-DR
  reg  [width-1:0] pins;             // instructions at the previous step
  wire fall = !tck && ptck;          // this step is a falling edge
  wire pre_rise = !tck;              // the next step is a rising edge
  wire sel_byp = bypass_sel || instructions == BYPASS || (!id && instructions == IDCODE);

  always @($global_clock) begin
    init <= 1'b0;
    ptck <= tck;
    pins <= instructions;
    if (!trst_n) begin
      gs <= TLR; ones <= 0; nsh <= 0; gvalid <= 0;
    end else if (pre_rise) begin
      gs   <= nxt(gs, tms);
      ones <= tms ? (ones == 5 ? 5 : ones + 1) : 0;
      nsh  <= (gs == CAPIR) ? 0 : (gs == SHIR && nsh != 3) ? nsh + 1 : nsh;
      gvalid <= (gs == SHDR);
      gtdi   <= tdi;
    end
  end

  always @($global_clock) begin
    if (!init) assume(tck != ptck);                  // tck toggles every step
    if (!init) assume(trst_n == $past(trst_n) || tck);
    if (init) assume(!trst_n && tck);
    if (!init && trst_n) begin
      assert(tap_state == (16'd1 << gs));            // S1 (one-hot, table)
      if (ones == 5) assert(gs == TLR);              // S2
      assert(extest == (instructions == 0));         // X
      assert(samp_load == (instructions == 2));
      if (!fall) assert(instructions == pins || !$past(trst_n));   // I2: falling edges only
      if (fall && gs != UPIR && gs != TLR) assert(instructions == pins);
      if (fall && gs == TLR) assert(instructions == RST_IR);
      if (!fall) assert(tdo_en == $past(tdo_en) || !$past(trst_n));   // D1
      if (fall) assert(tdo_en == (gs == SHIR || gs == SHDR));
      if (fall && gs == SHIR && nsh == 0) assert(tdo == 1'b1);     // I1
      if (fall && gs == SHIR && nsh == 1 && width > 1) assert(tdo == 1'b0);
      if (fall && gs == SHDR && gvalid && sel_byp && $past(sel_byp)) assert(tdo == gtdi);  // D2
    end
    cover(trst_n && fall && gs == UPIR && instructions != pins);
    cover(trst_n && fall && gs == SHDR && gvalid && sel_byp);
    cover(trst_n && gs == PSIR);
  end
endmodule
