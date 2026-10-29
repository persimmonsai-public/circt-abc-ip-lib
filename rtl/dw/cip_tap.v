// cip_tap -- internal helper (carries no vendor name) behind DW_tap and
// DW_tap_uc: an IEEE 1149.1 TAP controller with instruction, bypass and
// (id = 1) device-identification registers. Other data registers are
// outside, on clock_dr / shift_dr / update_dr, and return through so.
//   State machine: IEEE 1149.1, on the rising edge of tck; trst_n
//   (asynchronous, active low) forces Test-Logic-Reset. tap_state is
//   one-hot, bit = the standard's example state code:
//     Exit2-DR 0, Exit1-DR 1, Shift-DR 2, Pause-DR 3, Select-IR-Scan 4,
//     Update-DR 5, Capture-DR 6, Select-DR-Scan 7, Exit2-IR 8,
//     Exit1-IR 9, Shift-IR 10, Pause-IR 11, Run-Test/Idle 12,
//     Update-IR 13, Capture-IR 14, Test-Logic-Reset 15.
//   Instruction register: Capture-IR loads {sentinel_val[width-2:1], 01},
//   Shift-IR shifts tdi in at the MSB (LSB out first), and the parallel
//   instruction (instructions) is updated on the falling edge of tck in
//   Update-IR. Test-Logic-Reset loads IDCODE (id = 1) or BYPASS (all
//   ones). BYPASS = all ones.
//   Data register selected for Capture-DR / Shift-DR, first match:
//     bypass_sel = 1 or instruction BYPASS          -> bypass (captures 0)
//     id = 1 and (instruction IDCODE or dev_id_sel) -> 32-bit id_val
//     IDCODE with id = 0                            -> bypass
//     otherwise                                     -> external, via so
//   tdo / tdo_en change on the falling edge of tck: tdo_en = 1 in
//   Shift-IR and Shift-DR, tdo = the selected register's LSB (so for the
//   external one); tdo is undefined while tdo_en = 0.
//   shift_dr = Shift-DR; clock_dr = tck, held high outside Capture-DR and
//   Shift-DR; update_dr = Update-DR while tck is low. sync_capture_en =
//   Capture-DR and sync_update_dr = Update-DR (for data registers clocked
//   by tck with enables).
module cip_tap #(parameter width = 2, parameter id = 0, parameter idcode_opcode = 1) (
  input                tck,
  input                trst_n,
  input                tms,
  input                tdi,
  input                so,
  input                bypass_sel,
  input  [width-2:0]   sentinel_val,
  input                dev_id_sel,
  input  [31:0]        id_val,
  output               clock_dr,
  output               shift_dr,
  output               update_dr,
  output               tdo,
  output               tdo_en,
  output [15:0]        tap_state,
  output [width-1:0]   instructions,
  output               sync_capture_en,
  output               sync_update_dr
);
  localparam [3:0] EX2DR = 4'h0, EX1DR = 4'h1, SHDR = 4'h2, PSDR = 4'h3,
                   SELIR = 4'h4, UPDR = 4'h5, CAPDR = 4'h6, SELDR = 4'h7,
                   EX2IR = 4'h8, EX1IR = 4'h9, SHIR = 4'hA, PSIR = 4'hB,
                   RTI = 4'hC, UPIR = 4'hD, CAPIR = 4'hE, TLR = 4'hF;
  localparam [width-1:0] BYPASS = {width{1'b1}};
  localparam [width-1:0] IDCODE = idcode_opcode;
  localparam [width-1:0] RST_IR = (id != 0) ? IDCODE : BYPASS;

  reg [3:0] st, nx;
  always @* begin
    case (st)
      TLR:   nx = tms ? TLR   : RTI;
      RTI:   nx = tms ? SELDR : RTI;
      SELDR: nx = tms ? SELIR : CAPDR;
      CAPDR: nx = tms ? EX1DR : SHDR;
      SHDR:  nx = tms ? EX1DR : SHDR;
      EX1DR: nx = tms ? UPDR  : PSDR;
      PSDR:  nx = tms ? EX2DR : PSDR;
      EX2DR: nx = tms ? UPDR  : SHDR;
      UPDR:  nx = tms ? SELDR : RTI;
      SELIR: nx = tms ? TLR   : CAPIR;
      CAPIR: nx = tms ? EX1IR : SHIR;
      SHIR:  nx = tms ? EX1IR : SHIR;
      EX1IR: nx = tms ? UPIR  : PSIR;
      PSIR:  nx = tms ? EX2IR : PSIR;
      EX2IR: nx = tms ? UPIR  : SHIR;
      default: nx = tms ? SELDR : RTI;      // UPIR
    endcase
  end
  always @(posedge tck or negedge trst_n)
    if (!trst_n) st <= TLR;
    else         st <= nx;

  // instruction shift register (rising edge) and instruction (falling edge)
  reg [width-1:0] ir_sr, ir;
  // {sentinel_val[width-2:1], 0, 1}, written without a part-select that
  // would reverse at width = 2
  localparam [width-1:0] ONE = 1;
  wire [width-1:0] ir_cap = ({sentinel_val, 1'b0} & ~(ONE << 1)) | ONE;
  always @(posedge tck or negedge trst_n)
    if (!trst_n)          ir_sr <= {width{1'b0}};
    else if (st == CAPIR) ir_sr <= ir_cap;
    else if (st == SHIR)  ir_sr <= {tdi, ir_sr[width-1:1]};
  always @(negedge tck or negedge trst_n)
    if (!trst_n)         ir <= RST_IR;
    else if (st == TLR)  ir <= RST_IR;
    else if (st == UPIR) ir <= ir_sr;

  // data register selection
  wire sel_byp = bypass_sel | (ir == BYPASS) | ((id == 0) & (ir == IDCODE));
  wire sel_id  = ~sel_byp & (id != 0) & ((ir == IDCODE) | dev_id_sel);

  reg        byp;
  reg [31:0] idr;
  always @(posedge tck or negedge trst_n)
    if (!trst_n) begin byp <= 1'b0; idr <= 32'd0; end
    else begin
      if (st == CAPDR)     byp <= 1'b0;
      else if (st == SHDR) byp <= tdi;
      if (st == CAPDR)     idr <= id_val;
      else if (st == SHDR) idr <= {tdi, idr[31:1]};
    end

  wire dr_out = sel_byp ? byp : sel_id ? idr[0] : so;
  reg  tdo_q, en_q;
  always @(negedge tck or negedge trst_n)
    if (!trst_n) begin tdo_q <= 1'b0; en_q <= 1'b0; end
    else begin
      tdo_q <= (st == SHIR) ? ir_sr[0] : dr_out;
      en_q  <= (st == SHIR) | (st == SHDR);
    end

  assign tdo             = tdo_q;
  assign tdo_en          = en_q;
  assign tap_state       = 16'd1 << st;
  assign instructions    = ir;
  assign shift_dr        = (st == SHDR);
  assign clock_dr        = tck | ~((st == CAPDR) | (st == SHDR));
  assign update_dr       = ~tck & (st == UPDR);
  assign sync_capture_en = (st == CAPDR);
  assign sync_update_dr  = (st == UPDR);
endmodule
