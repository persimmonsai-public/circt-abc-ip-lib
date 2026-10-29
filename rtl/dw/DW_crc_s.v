// DW_crc_s -- universal synchronous (clocked) CRC generator/checker.
//   The polynomial, crc_cfg (INIT, XOROUT) and bit_order (stream order of a
//   data word, crc_out orientation) mean exactly what they mean for
//   DW_crc_p; see DW_crc_p.v.
//   Register R (natural orientation, before XOROUT); priority:
//     rst_n    asynchronous, active low: R = INIT, draining stops
//     init_n   synchronous, active low:  the same (not gated by enable)
//     enable   0 freezes every register (below only when enable = 1)
//     draining: the next data_width bits of the latched CRC go out on
//              data_out and are also shifted into R
//     ld_crc_n low: R is loaded so that crc_out == crc_in next cycle
//     drain    high: the CRC C = R ^ XOROUT is latched and the next
//              ceil(poly_size/data_width) cycles drain it, highest
//              coefficient first, in the stream order of bit_order
//     otherwise R absorbs data_in (data_width bits per cycle)
//   data_out = data_in, or the drained CRC word while draining
//   draining = 1 during the drain cycles; drain_done = 1 for the enabled
//     cycle after the last one
//   crc_out  = C presented as bit_order says (always valid)
//   crc_ok   = R holds the residual of a valid record: after a message
//     followed by its CRC (fed on data_in, or drained), crc_ok = 1.
//   When poly_size is not a multiple of data_width the last drained word
//   carries zeros after the CRC.
// Library-defined: all of the control behaviour above (no public
// datasheet). Interface: Synopsys's public DW_crc_s_inst.v / _inst.vhd.
module DW_crc_s #(parameter data_width = 16, parameter poly_size = 16,
                  parameter crc_cfg = 7, parameter bit_order = 3,
                  parameter poly_coef0 = 4129, parameter poly_coef1 = 0,
                  parameter poly_coef2 = 0, parameter poly_coef3 = 0) (
  input                   clk,
  input                   rst_n,
  input                   init_n,
  input                   enable,
  input                   drain,
  input                   ld_crc_n,
  input  [data_width-1:0] data_in,
  input  [poly_size-1:0]  crc_in,
  output                  draining,
  output                  drain_done,
  output                  crc_ok,
  output [data_width-1:0] data_out,
  output [poly_size-1:0]  crc_out
);
  localparam integer W = data_width;
  localparam integer N = poly_size;
  localparam integer G = (W % 8 == 0) ? 8 : W;
  localparam integer D = (N + W - 1) / W;          // drain cycles
  localparam integer SW = D * W;                   // drain register width
  localparam integer DCW = $clog2(D + 1);
  localparam [15:0] C0 = poly_coef0, C1 = poly_coef1, C2 = poly_coef2, C3 = poly_coef3;
  localparam [63:0] PC = {C3, C2, C1, C0};
  localparam [N-1:0] P = PC[N-1:0];
  localparam [N-1:0] INIT = (crc_cfg % 2) ? {N{1'b1}} : {N{1'b0}};
  localparam integer XS = (crc_cfg / 2) % 4;
  localparam [63:0] XP64 = (XS == 1) ? {64{1'b1}} : (XS == 2) ? {32{2'b01}}
                         : (XS == 3) ? {32{2'b10}} : 64'd0;
  localparam [N-1:0] XP = XP64[N-1:0];
  localparam [0:0] REFL = (bit_order == 1) || (bit_order == 2);

  reg  [N-1:0]   R;
  reg  [SW-1:0]  S;
  reg  [DCW-1:0] dcnt;
  reg            done;
  wire           drn = (dcnt != 0);

  // drained word: stream position j carries S[SW-1-j]
  wire [W-1:0] ch = S[SW-1 -: W];
  wire [W-1:0] dword;
  wire [W-1:0] word = drn ? dword : data_in;

  wire [N*(W+1)-1:0] r;
  assign r[N-1:0] = R;
  genvar j, i;
  generate for (j = 0; j < W; j = j + 1) begin : g_bit
    localparam integer B = (bit_order == 0) ? (W - 1 - j)
                         : (bit_order == 1) ? j
                         : (bit_order == 2) ? (W - (j / G + 1) * G + (j % G))
                         :                    ((j / G) * G + G - 1 - (j % G));
    assign dword[B] = ch[W-1-j];
    wire [N-1:0] cur = r[j*N +: N];
    wire         fb  = cur[N-1] ^ word[B];
    assign r[(j+1)*N +: N] = {cur[N-2:0], 1'b0} ^ (P & {N{fb}});
  end endgenerate
  wire [N-1:0] r_upd = r[W*N +: N];

  // residual of a valid record: 0 shifted with XOROUT's bits, msb first
  wire [N*(N+1)-1:0] q;
  assign q[N-1:0] = {N{1'b0}};
  generate for (j = 0; j < N; j = j + 1) begin : g_res
    wire [N-1:0] cur = q[j*N +: N];
    wire         fb  = cur[N-1] ^ XP[N-1-j];
    assign q[(j+1)*N +: N] = {cur[N-2:0], 1'b0} ^ (P & {N{fb}});
  end endgenerate
  wire [N-1:0] res = q[N*N +: N];

  wire [N-1:0] c = R ^ XP;
  wire [N-1:0] crc_in_nat;
  generate for (i = 0; i < N; i = i + 1) begin : g_map
    assign crc_out[i]    = REFL ? c[N-1-i] : c[i];
    assign crc_in_nat[i] = REFL ? crc_in[N-1-i] : crc_in[i];
  end endgenerate
  wire [SW-1:0] s_load;                       // C, then zero padding
  generate if (SW == N) begin : g_nopad
    assign s_load = c;
  end else begin : g_pad
    assign s_load = {c, {(SW-N){1'b0}}};
  end endgenerate

  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      R <= INIT; S <= {SW{1'b0}}; dcnt <= {DCW{1'b0}}; done <= 1'b0;
    end else if (!init_n) begin
      R <= INIT; S <= {SW{1'b0}}; dcnt <= {DCW{1'b0}}; done <= 1'b0;
    end else if (enable) begin
      if (drn) begin
        R <= r_upd; S <= S << W; dcnt <= dcnt - 1'b1; done <= (dcnt == 1);
      end else if (!ld_crc_n) begin
        R <= crc_in_nat ^ XP; done <= 1'b0;
      end else if (drain) begin
        S <= s_load; dcnt <= D; done <= 1'b0;
      end else begin
        R <= r_upd; done <= 1'b0;
      end
    end
  assign draining   = drn;
  assign drain_done = done;
  assign data_out   = word;
  assign crc_ok     = (R == res);
endmodule
