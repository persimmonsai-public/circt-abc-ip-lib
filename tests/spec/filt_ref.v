// Reference models for the filter family (doc/families/filt.md), compared
// cycle by cycle with the implementation by random simulation. Written
// unlike the RTL: sample and coefficient arrays, sums in wide signed
// integers, the sequential filter's result computed in one step when its
// cycle count runs out. Simulation only.

module DW_fir_ref #(parameter data_in_width = 8, parameter coef_width = 8,
                    parameter data_out_width = 16, parameter order = 6) (
  input clk, rst_n, coef_shift_en, tc, input [data_in_width-1:0] data_in,
  input [coef_width-1:0] coef_in, input [data_out_width-1:0] init_acc_val,
  output reg [data_out_width-1:0] data_out, output [coef_width-1:0] coef_out);
  localparam integer W = data_in_width + coef_width + data_out_width + 16;
  reg [coef_width-1:0] c [0:order-1];
  reg [data_in_width-1:0] x [0:order-1];         // x[0] unused (data_in)
  reg signed [W-1:0] s, a, b;
  integer k;
  always @* begin
    s = init_acc_val;
    for (k = 0; k < order; k = k + 1) begin
      a = (k == 0) ? (tc ? $signed(data_in) : $signed({1'b0, data_in}))
                   : (tc ? $signed(x[k]) : $signed({1'b0, x[k]}));
      b = tc ? $signed(c[k]) : $signed({1'b0, c[k]});
      s = s + a * b;
    end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      data_out <= 0;
      for (k = 0; k < order; k = k + 1) begin c[k] <= 0; x[k] <= 0; end
    end else begin
      data_out <= s[data_out_width-1:0];
      for (k = order - 1; k >= 1; k = k - 1) x[k] <= (k == 1) ? data_in : x[k-1];
      if (coef_shift_en) for (k = order - 1; k >= 0; k = k - 1) c[k] <= (k == 0) ? coef_in : c[k-1];
    end
  assign coef_out = c[order-1];
endmodule

// DW_fir_seq: a run starts a count of `order` edges; the result is the
// whole sum with the coefficients as they are when the count runs out (X
// if they changed meanwhile).
module DW_fir_seq_ref #(parameter data_in_width = 8, parameter coef_width = 8,
                        parameter data_out_width = 16, parameter order = 6) (
  input clk, rst_n, coef_shift_en, tc, run, input [data_in_width-1:0] data_in,
  input [coef_width-1:0] coef_in, input [data_out_width-1:0] init_acc_val,
  output reg start, output hold, output reg [data_out_width-1:0] data_out);
  localparam integer W = data_in_width + coef_width + data_out_width + 16;
  reg [coef_width-1:0] c [0:order-1];
  reg [data_in_width-1:0] x [0:order-1];
  reg [data_out_width-1:0] init;
  reg signed [W-1:0] s, a, b;
  reg dirty, tcs;
  integer k, left;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      data_out <= 0; start <= 0; left = 0; dirty = 0;
      for (k = 0; k < order; k = k + 1) begin c[k] = 0; x[k] = 0; end
    end else begin
      start <= (left == 0) && run;
      if (left == 0 && run) begin
        for (k = order - 1; k >= 0; k = k - 1) x[k] = (k == 0) ? data_in : x[k-1];
        init = init_acc_val; left = order; dirty = 0;
      end else if (left > 0) begin
        // the RTL reads tc at every tap edge: it must not change meanwhile
        if (left == order) tcs = tc; else if (tc !== tcs) dirty = 1;
        left = left - 1;
        if (left == 0) begin
          s = init;
          for (k = 0; k < order; k = k + 1) begin
            a = tcs ? $signed(x[k]) : $signed({1'b0, x[k]});
            b = tcs ? $signed(c[k]) : $signed({1'b0, c[k]});
            s = s + a * b;
          end
          data_out <= dirty ? {data_out_width{1'bx}} : s[data_out_width-1:0];
        end
      end
      if (coef_shift_en) begin
        for (k = order - 1; k >= 0; k = k - 1) c[k] = (k == 0) ? coef_in : c[k-1];
        if (left > 0) dirty = 1;
      end
    end
  assign hold = (left == 0);
endmodule

// Biquad, direct form II, in 128-bit signed integers. floor(v / 2^n) is
// written as a loop of halvings that round toward minus infinity.
module iir_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                 parameter frac_data_out_width = 4, parameter feedback_width = 12,
                 parameter max_coef_width = 8, parameter frac_coef_width = 4,
                 parameter saturation_mode = 0, parameter out_reg = 1,
                 parameter rst_sync = 0) (
  input clk, rst_n, init_n, enable,
  input [max_coef_width-1:0] A1_coef, A2_coef, B0_coef, B1_coef, B2_coef,
  input [data_in_width-1:0] data_in,
  output [data_out_width-1:0] data_out, output saturation);
  reg signed [127:0] w1, w2, wn, y, t, lo, hi;
  reg signed [127:0] a1, a2, b0, b1, b2, x;
  reg sat_now, sticky, sat_q;
  reg [data_out_width-1:0] y_q;
  integer i;
  function signed [127:0] fl(input signed [127:0] v, input integer n);  // floor(v / 2^n)
    integer j;
    begin
      fl = v;
      for (j = 0; j < n; j = j + 1) fl = (fl < 0 && fl[0]) ? (fl - 1) / 2 : fl / 2;
    end
  endfunction
  always @* begin
    a1 = $signed(A1_coef); a2 = $signed(A2_coef);
    b0 = $signed(B0_coef); b1 = $signed(B1_coef); b2 = $signed(B2_coef);
    x  = $signed(data_in);
    sat_now = 0;
    t  = x + fl(a1 * w1 + a2 * w2, frac_coef_width);
    hi = (128'sd1 <<< (feedback_width - 1)) - 1; lo = -(128'sd1 <<< (feedback_width - 1));
    if (t > hi) begin wn = hi; sat_now = 1; end
    else if (t < lo) begin wn = lo; sat_now = 1; end
    else wn = t;
    t = b0 * wn + b1 * w1 + b2 * w2;
    for (i = 0; i < frac_data_out_width; i = i + 1) t = t * 2;
    t = fl(t, frac_coef_width);
    hi = (128'sd1 <<< (data_out_width - 1)) - 1; lo = -(128'sd1 <<< (data_out_width - 1));
    if (t > hi) begin y = hi; sat_now = 1; end
    else if (t < lo) begin y = lo; sat_now = 1; end
    else y = t;
  end
  task clr; begin w1 <= 0; w2 <= 0; y_q <= 0; sat_q <= 0; sticky <= 0; end endtask
  task tick; if (enable) begin
    w1 <= wn; w2 <= w1; y_q <= y[data_out_width-1:0];
    sat_q <= saturation_mode ? (sticky || sat_now) : sat_now;
    sticky <= sticky || sat_now;
  end endtask
  generate if (rst_sync == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else if (!init_n) clr; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n || !init_n) clr; else tick;
  end endgenerate
  assign data_out   = out_reg ? y_q : y[data_out_width-1:0];
  assign saturation = out_reg ? sat_q : (saturation_mode ? (sticky || sat_now) : sat_now);
endmodule

module DW_iir_dc_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                       parameter frac_data_out_width = 4, parameter feedback_width = 12,
                       parameter max_coef_width = 8, parameter frac_coef_width = 4,
                       parameter saturation_mode = 0, parameter out_reg = 1) (
  input clk, rst_n, init_n, enable,
  input [max_coef_width-1:0] A1_coef, A2_coef, B0_coef, B1_coef, B2_coef,
  input [data_in_width-1:0] data_in, output [data_out_width-1:0] data_out, output saturation);
  iir_ref #(data_in_width, data_out_width, frac_data_out_width, feedback_width, max_coef_width,
            frac_coef_width, saturation_mode, out_reg, 0) u (
    clk, rst_n, init_n, enable, A1_coef, A2_coef, B0_coef, B1_coef, B2_coef, data_in,
    data_out, saturation);
endmodule

module DW_iir_sc_ref #(parameter data_in_width = 4, parameter data_out_width = 6,
                       parameter frac_data_out_width = 0, parameter feedback_width = 8,
                       parameter max_coef_width = 4, parameter frac_coef_width = 0,
                       parameter saturation_mode = 1, parameter out_reg = 1,
                       parameter A1_coef = -2, parameter A2_coef = 3, parameter B0_coef = 5,
                       parameter B1_coef = -6, parameter B2_coef = -2) (
  input clk, rst_n, init_n, enable, input [data_in_width-1:0] data_in,
  output [data_out_width-1:0] data_out, output saturation);
  wire [max_coef_width-1:0] a1 = A1_coef, a2 = A2_coef, b0 = B0_coef, b1 = B1_coef, b2 = B2_coef;
  iir_ref #(data_in_width, data_out_width, frac_data_out_width, feedback_width, max_coef_width,
            frac_coef_width, saturation_mode, out_reg, 1) u (
    clk, rst_n, init_n, enable, a1, a2, b0, b1, b2, data_in, data_out, saturation);
endmodule
