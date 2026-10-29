// Reference models for the JTAG family (doc/families/jtag.md), compared
// cycle by cycle with the implementation by flow/hooks/mem.py (phased
// stimulus: tck edges never coincide with input changes). Written unlike
// the RTL: the state machine is a transition table filled at time 0,
// registers are bit arrays shifted by loops. Simulation only.

module tap_ref #(parameter width = 2, parameter id = 0, parameter idcode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  input dev_id_sel, input [31:0] id_val,
  output clock_dr, shift_dr, update_dr, output reg tdo, output reg tdo_en,
  output [15:0] tap_state, output reg [width-1:0] instructions,
  output sync_capture_en, sync_update_dr);
  // state codes as in IEEE 1149.1's example assignment
  integer TLR = 15, RTI = 12, SELDR = 7, CAPDR = 6, SHDR = 2, EX1DR = 1, PSDR = 3,
          EX2DR = 0, UPDR = 5, SELIR = 4, CAPIR = 14, SHIR = 10, EX1IR = 9,
          PSIR = 11, EX2IR = 8, UPIR = 13;
  integer next0 [0:15], next1 [0:15];
  integer st, k;
  initial begin
    next0[TLR] = RTI;    next1[TLR] = TLR;
    next0[RTI] = RTI;    next1[RTI] = SELDR;
    next0[SELDR] = CAPDR; next1[SELDR] = SELIR;
    next0[CAPDR] = SHDR; next1[CAPDR] = EX1DR;
    next0[SHDR] = SHDR;  next1[SHDR] = EX1DR;
    next0[EX1DR] = PSDR; next1[EX1DR] = UPDR;
    next0[PSDR] = PSDR;  next1[PSDR] = EX2DR;
    next0[EX2DR] = SHDR; next1[EX2DR] = UPDR;
    next0[UPDR] = RTI;   next1[UPDR] = SELDR;
    next0[SELIR] = CAPIR; next1[SELIR] = TLR;
    next0[CAPIR] = SHIR; next1[CAPIR] = EX1IR;
    next0[SHIR] = SHIR;  next1[SHIR] = EX1IR;
    next0[EX1IR] = PSIR; next1[EX1IR] = UPIR;
    next0[PSIR] = PSIR;  next1[PSIR] = EX2IR;
    next0[EX2IR] = SHIR; next1[EX2IR] = UPIR;
    next0[UPIR] = RTI;   next1[UPIR] = SELDR;
  end
  reg irs [0:width-1];
  reg idb [0:31];
  reg byp;
  wire [width-1:0] all1 = {width{1'b1}};
  wire [width-1:0] rst_ir = id ? idcode : all1;
  wire use_byp = bypass_sel || instructions == all1 || (!id && instructions == idcode);
  wire use_id  = !use_byp && id && (instructions == idcode || dev_id_sel);
  always @(posedge tck or negedge trst_n)
    if (!trst_n) begin
      st <= TLR; byp <= 0;
      for (k = 0; k < width; k = k + 1) irs[k] <= 0;
      for (k = 0; k < 32; k = k + 1) idb[k] <= 0;
    end else begin
      st <= tms ? next1[st] : next0[st];
      if (st == CAPIR)
        for (k = 0; k < width; k = k + 1) irs[k] <= (k == 0) ? 1'b1 : (k == 1) ? 1'b0 : sentinel_val[k-1];
      if (st == SHIR)
        for (k = 0; k < width; k = k + 1) irs[k] <= (k == width - 1) ? tdi : irs[k+1];
      if (st == CAPDR) begin
        byp <= 0;
        for (k = 0; k < 32; k = k + 1) idb[k] <= id_val[k];
      end
      if (st == SHDR) begin
        byp <= tdi;
        for (k = 0; k < 32; k = k + 1) idb[k] <= (k == 31) ? tdi : idb[k+1];
      end
    end
  always @(negedge tck or negedge trst_n)
    if (!trst_n) begin instructions <= rst_ir; tdo <= 0; tdo_en <= 0; end
    else begin
      if (st == TLR) instructions <= rst_ir;
      if (st == UPIR) for (k = 0; k < width; k = k + 1) instructions[k] <= irs[k];
      tdo_en <= (st == SHIR || st == SHDR);
      tdo <= (st == SHIR) ? irs[0] : use_byp ? byp : use_id ? idb[0] : so;
    end
  assign tap_state       = 16'd1 << st;
  assign shift_dr        = (st == SHDR);
  assign clock_dr        = (st == CAPDR || st == SHDR) ? tck : 1'b1;
  assign update_dr       = (st == UPDR) && !tck;
  assign sync_capture_en = (st == CAPDR);
  assign sync_update_dr  = (st == UPDR);
endmodule

module DW_tap_ref #(parameter width = 2, parameter id = 0, parameter version = 0,
                    parameter part = 0, parameter man_num = 0, parameter sync_mode = 0,
                    parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  output clock_dr, shift_dr, update_dr, tdo, tdo_en, output [15:0] tap_state,
  output extest, samp_load, output [width-1:0] instructions,
  output sync_capture_en, sync_update_dr, input test);
  wire [31:0] idv = (version << 28) | (part << 12) | (man_num << 1) | 1;
  tap_ref #(width, id, 1) u (tck, trst_n, tms, tdi, so, bypass_sel, sentinel_val, 1'b0, idv,
    clock_dr, shift_dr, update_dr, tdo, tdo_en, tap_state, instructions,
    sync_capture_en, sync_update_dr);
  assign extest    = (instructions == 0);
  assign samp_load = (instructions == 2);
endmodule

module DW_tap_uc_ref #(parameter width = 2, parameter id = 0, parameter idcode_opcode = 1,
                       parameter version = 0, parameter part = 0, parameter man_num = 0,
                       parameter sync_mode = 0, parameter tst_mode = 1) (
  input tck, trst_n, tms, tdi, so, bypass_sel, input [width-2:0] sentinel_val,
  input device_id_sel, user_code_sel, input [31:0] user_code_val, input [3:0] ver,
  input ver_sel, input [15:0] part_num, input part_num_sel, input [10:0] mnfr_id,
  input mnfr_id_sel,
  output clock_dr, shift_dr, update_dr, tdo, tdo_en, output [15:0] tap_state,
  output [width-1:0] instructions, output sync_capture_en, sync_update_dr, input test);
  wire [31:0] v = ver_sel ? ver : version;
  wire [31:0] p = part_num_sel ? part_num : part;
  wire [31:0] m = mnfr_id_sel ? mnfr_id : man_num;
  wire [31:0] idv = user_code_sel ? user_code_val : (v << 28) | (p << 12) | (m << 1) | 1;
  tap_ref #(width, id, idcode_opcode) u (tck, trst_n, tms, tdi, so, bypass_sel, sentinel_val,
    device_id_sel, idv, clock_dr, shift_dr, update_dr, tdo, tdo_en, tap_state, instructions,
    sync_capture_en, sync_update_dr);
endmodule

// ---------------------------------------------------- boundary-scan cells
// One parameterized cell model; `kind` is the BC_ number. Capture source
// and output muxes are written as case statements on the kind.
module bc_ref #(parameter kind = 1) (
  input capture_clk, update_clk, capture_en, update_en, shift_dr, mode, mode1, mode2,
  intest, si, data_in, pin_input, control_out, output_data,
  output reg data_out, output reg ic_input, output so);
  reg c, u, src;
  // data_out first: kinds 2 and 5 capture it, and an always block does not
  // wake up again on its own writes (src would read the old data_out)
  always @* begin
    case (kind)
      1, 2, 5: data_out = mode ? u : data_in;
      3:       data_out = mode ? c : data_in;
      4:       data_out = data_in;
      7:       data_out = mode1 ? u : output_data;
      9:       data_out = mode2 ? u : output_data;
      default: data_out = mode ? u : output_data; // 8, 10
    endcase
    case (kind)
      1, 3, 4: src = data_in;
      2:       src = data_out;
      5:       src = intest ? data_out : data_in;
      7:       src = control_out ? output_data : pin_input;
      9:       src = mode1 ? output_data : pin_input;
      default: src = pin_input;                 // 8, 10
    endcase
    ic_input = (kind == 7) ? (mode2 ? u : pin_input) : pin_input;
  end
  always @(posedge capture_clk) if (capture_en == 1'b0) c <= shift_dr ? si : src;
  always @(posedge update_clk)  if (update_en == 1'b1) u <= c;
  assign so = c;
endmodule

module DW_bc_1_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode, input si, input data_in, output data_out, output so);
  bc_ref #(1) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(data_in), .pin_input(1'b0), .control_out(1'b0), .output_data(1'b0), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_2_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode, input si, input data_in, output data_out, output so);
  bc_ref #(2) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(data_in), .pin_input(1'b0), .control_out(1'b0), .output_data(1'b0), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_3_ref (input capture_clk, input capture_en, input shift_dr, input mode, input si, input data_in, output data_out, output so);
  bc_ref #(3) u (.capture_clk(capture_clk), .update_clk(1'b0), .capture_en(capture_en), .update_en(1'b0), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(data_in), .pin_input(1'b0), .control_out(1'b0), .output_data(1'b0), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_4_ref (input capture_clk, input capture_en, input shift_dr, input si, input data_in, output so, output data_out);
  bc_ref #(4) u (.capture_clk(capture_clk), .update_clk(1'b0), .capture_en(capture_en), .update_en(1'b0), .shift_dr(shift_dr), .mode(1'b0), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(data_in), .pin_input(1'b0), .control_out(1'b0), .output_data(1'b0), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_5_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode, input intest, input si, input data_in, output data_out, output so);
  bc_ref #(5) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(intest), .si(si), .data_in(data_in), .pin_input(1'b0), .control_out(1'b0), .output_data(1'b0), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_7_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode1, input mode2, input si, input pin_input, input control_out, input output_data, output ic_input, output data_out, output so);
  bc_ref #(7) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(1'b0), .mode1(mode1), .mode2(mode2), .intest(1'b0), .si(si), .data_in(1'b0), .pin_input(pin_input), .control_out(control_out), .output_data(output_data), .data_out(data_out), .ic_input(ic_input), .so(so));
endmodule

module DW_bc_8_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode, input si, input pin_input, input output_data, output ic_input, output data_out, output so);
  bc_ref #(8) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(1'b0), .pin_input(pin_input), .control_out(1'b0), .output_data(output_data), .data_out(data_out), .ic_input(ic_input), .so(so));
endmodule

module DW_bc_9_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode1, input mode2, input si, input pin_input, input output_data, output data_out, output so);
  bc_ref #(9) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(1'b0), .mode1(mode1), .mode2(mode2), .intest(1'b0), .si(si), .data_in(1'b0), .pin_input(pin_input), .control_out(1'b0), .output_data(output_data), .data_out(data_out), .ic_input(), .so(so));
endmodule

module DW_bc_10_ref (input capture_clk, input update_clk, input capture_en, input update_en, input shift_dr, input mode, input si, input pin_input, input output_data, output data_out, output so);
  bc_ref #(10) u (.capture_clk(capture_clk), .update_clk(update_clk), .capture_en(capture_en), .update_en(update_en), .shift_dr(shift_dr), .mode(mode), .mode1(1'b0), .mode2(1'b0), .intest(1'b0), .si(si), .data_in(1'b0), .pin_input(pin_input), .control_out(1'b0), .output_data(output_data), .data_out(data_out), .ic_input(), .so(so));
endmodule
