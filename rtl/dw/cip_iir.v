// cip_iir -- internal helper (carries no vendor name) behind DW_iir_dc and
// DW_iir_sc: a second-order (biquad) IIR filter, direct form II.
//   Numbers: data_in is a two's complement integer; the coefficients are
//   two's complement with Fc = frac_coef_width fraction bits; the state w
//   is a feedback_width-bit two's complement integer; data_out has
//   Fo = frac_data_out_width fraction bits.
//   Each enabled sample n:
//     w[n]     = sat_fb( x[n] + floor((A1 w[n-1] + A2 w[n-2]) / 2^Fc) )
//     data_out = sat_out( floor((B0 w[n] + B1 w[n-1] + B2 w[n-2]) * 2^Fo / 2^Fc) )
//   sat_* clamp to the two's complement range of the width. saturation = 1
//   when either clamp acted for that sample (saturation_mode = 0), or at
//   any sample since the last reset / init (saturation_mode = 1).
//   enable = 1 at a rising edge moves the state (w[n-2] <= w[n-1],
//   w[n-1] <= w[n]); enable = 0 holds every register.
//   out_reg = 1: data_out and saturation are registers loaded with the
//   values of the enabled sample; 0: combinational from the current
//   data_in and state.
//   rst_n: asynchronous (rst_sync = 0) or synchronous (1); init_n:
//   synchronous; both active low, both clear every register.
module cip_iir #(parameter data_in_width = 8, parameter data_out_width = 16,
                 parameter frac_data_out_width = 4, parameter feedback_width = 12,
                 parameter max_coef_width = 8, parameter frac_coef_width = 4,
                 parameter saturation_mode = 0, parameter out_reg = 1,
                 parameter rst_sync = 0) (
  input                       clk,
  input                       rst_n,
  input                       init_n,
  input                       enable,
  input  [max_coef_width-1:0] A1_coef,
  input  [max_coef_width-1:0] A2_coef,
  input  [max_coef_width-1:0] B0_coef,
  input  [max_coef_width-1:0] B1_coef,
  input  [max_coef_width-1:0] B2_coef,
  input  [data_in_width-1:0]  data_in,
  output [data_out_width-1:0] data_out,
  output                      saturation
);
  localparam integer FB = feedback_width, MC = max_coef_width, DI = data_in_width;
  localparam integer OW = data_out_width;
  localparam integer FC = frac_coef_width, FO = frac_data_out_width;
  // wide enough for three products, the input, and a left shift by FO
  localparam integer AW0 = FB + MC + 2 + FO;
  localparam integer AW  = ((AW0 > DI + 2) ? AW0 : DI + 2) + 2;
  localparam integer SL  = (FO >= FC) ? FO - FC : 0;     // output alignment
  localparam integer SR  = (FO >= FC) ? 0 : FC - FO;
  localparam [AW-1:0] ONE = 1;

  reg signed [FB-1:0] w1, w2;

  wire signed [AW-1:0] a1 = $signed(A1_coef), a2 = $signed(A2_coef);
  wire signed [AW-1:0] b0 = $signed(B0_coef), b1 = $signed(B1_coef), b2 = $signed(B2_coef);
  wire signed [AW-1:0] sw1 = w1, sw2 = w2;
  wire signed [AW-1:0] sx  = $signed(data_in);

  // feedback: x + floor((A1 w1 + A2 w2) / 2^FC), clamped to FB bits
  wire signed [AW-1:0] fbs  = (a1 * sw1 + a2 * sw2) >>> FC;
  wire signed [AW-1:0] wn_x = sx + fbs;
  wire signed [AW-1:0] fmax = (ONE << (FB - 1)) - ONE;
  wire signed [AW-1:0] fmin = ~fmax;
  wire                 fb_hi = wn_x > fmax, fb_lo = wn_x < fmin;
  wire signed [AW-1:0] wn_c  = fb_hi ? fmax : fb_lo ? fmin : wn_x;
  wire signed [FB-1:0] wn    = wn_c[FB-1:0];

  // output: (B0 w + B1 w1 + B2 w2) * 2^FO / 2^FC, floor, clamped to OW bits
  wire signed [AW-1:0] swn  = wn;
  wire signed [AW-1:0] ys   = b0 * swn + b1 * sw1 + b2 * sw2;
  wire signed [AW-1:0] yal  = (ys <<< SL) >>> SR;
  wire signed [AW-1:0] omax = (ONE << (OW - 1)) - ONE;
  wire signed [AW-1:0] omin = ~omax;
  wire                 o_hi = yal > omax, o_lo = yal < omin;
  wire signed [AW-1:0] yc   = o_hi ? omax : o_lo ? omin : yal;
  wire [OW-1:0]        y    = yc[OW-1:0];
  wire                 sat_now = fb_hi | fb_lo | o_hi | o_lo;

  reg [OW-1:0] y_q;
  reg          sat_q, sticky;
  wire         clr = !init_n;
  generate
    if (rst_sync == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          w1 <= {FB{1'b0}}; w2 <= {FB{1'b0}}; y_q <= {OW{1'b0}}; sat_q <= 1'b0; sticky <= 1'b0;
        end else if (clr) begin
          w1 <= {FB{1'b0}}; w2 <= {FB{1'b0}}; y_q <= {OW{1'b0}}; sat_q <= 1'b0; sticky <= 1'b0;
        end else if (enable) begin
          w1 <= wn; w2 <= w1; y_q <= y;
          sat_q  <= (saturation_mode != 0) ? (sticky | sat_now) : sat_now;
          sticky <= sticky | sat_now;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n || clr) begin
          w1 <= {FB{1'b0}}; w2 <= {FB{1'b0}}; y_q <= {OW{1'b0}}; sat_q <= 1'b0; sticky <= 1'b0;
        end else if (enable) begin
          w1 <= wn; w2 <= w1; y_q <= y;
          sat_q  <= (saturation_mode != 0) ? (sticky | sat_now) : sat_now;
          sticky <= sticky | sat_now;
        end
    end
  endgenerate

  assign data_out   = (out_reg != 0) ? y_q : y;
  assign saturation = (out_reg != 0) ? sat_q
                    : ((saturation_mode != 0) ? (sticky | sat_now) : sat_now);
endmodule
