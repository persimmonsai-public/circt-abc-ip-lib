// DW_fir_seq -- sequential FIR filter: one multiply-accumulate per cycle.
//   Coefficients: loaded serially as DW_fir (coef_shift_en, coef_in;
//   c[order-1] weights the oldest sample). Change them only while hold = 1.
//   Handshake: at a rising edge with run = 1 while idle (hold = 1), data_in
//   enters the sample delay line, init_acc_val is captured, start = 1 for
//   the next cycle and hold falls. The sum
//     init_acc_val + sum_{k=0}^{order-1} c[k] * x[k]
//   (x[0] the new sample, x[k] the sample taken k runs earlier) is built
//   one tap per edge; after `order` edges data_out is loaded and hold
//   rises again. run is ignored while busy. tc as DW_fir; the sum is mod
//   2^data_out_width; data_out holds its value between samples.
//   rst_n: asynchronous, active low; clears everything (hold = 1).
module DW_fir_seq #(parameter data_in_width = 8, parameter coef_width = 8,
                    parameter data_out_width = 16, parameter order = 6) (
  input                       clk,
  input                       rst_n,
  input                       coef_shift_en,
  input                       tc,
  input                       run,
  input  [data_in_width-1:0]  data_in,
  input  [coef_width-1:0]     coef_in,
  input  [data_out_width-1:0] init_acc_val,
  output                      start,
  output                      hold,
  output [data_out_width-1:0] data_out
);
  localparam integer DW = data_in_width, CW = coef_width, OW = data_out_width;
  localparam integer P  = DW + CW;
  localparam integer XW = (OW > P) ? OW : P;
  localparam integer TW = $clog2(order + 1);

  reg  [order*CW-1:0] c;
  reg  [order*DW-1:0] xd;                // x[k] at xd[k*DW +: DW]
  reg  [OW-1:0]       acc, out_q;
  reg  [TW-1:0]       tap;               // taps still to add; 0 = idle
  reg                 start_q;

  wire idle = (tap == 0);
  wire go   = idle & run;

  // the tap added at this edge: k = order - tap
  wire [TW-1:0] k = order - tap;
  wire [P-1:0]  p;
  DW02_mult #(DW, CW) u_m (.A(xd[k*DW +: DW]), .B(c[k*CW +: CW]), .TC(tc), .PRODUCT(p));
  wire [XW:0]   pe  = {{(XW+1-P){tc & p[P-1]}}, p};
  wire [XW:0]   sum = {{(XW+1-OW){1'b0}}, acc} + pe;

  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      c <= {(order*CW){1'b0}}; xd <= {(order*DW){1'b0}}; acc <= {OW{1'b0}};
      out_q <= {OW{1'b0}}; tap <= {TW{1'b0}}; start_q <= 1'b0;
    end else begin
      if (coef_shift_en) c <= {c[(order-1)*CW-1:0], coef_in};
      start_q <= go;
      if (go) begin
        xd  <= {xd[(order-1)*DW-1:0], data_in};
        acc <= init_acc_val;
        tap <= order;
      end else if (!idle) begin
        acc <= sum[OW-1:0];
        tap <= tap - 1'b1;
        if (tap == 1) out_q <= sum[OW-1:0];
      end
    end
  assign start    = start_q;
  assign hold     = idle;
  assign data_out = out_q;
endmodule
