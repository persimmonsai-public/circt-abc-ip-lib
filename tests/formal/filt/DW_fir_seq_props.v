// Port-level properties of DW_fir_seq (flow/formal.py). Derived from the
// contract in rtl/dw/DW_fir_seq.v's header, doc/families/filt.md
// ("Library-defined behaviour": the coefficients, DW_fir_seq handshake and
// rst_n rows) and doc/ip/DW_fir_seq.md, not from the implementation: the
// only state here is ghost state rebuilt from the ports.
//   K  coefficients: coef_shift_en = 1 at an edge loads c[0] from coef_in
//      and moves c[k-1] to c[k]                              (filt.md "coefficients")
//   S  run = 1 at an edge while idle (hold = 1) takes data_in into the sample
//      line (x[0] = data_in, x[k] = the sample taken k runs earlier) and
//      captures init_acc_val; start = 1 for the next cycle only, hold
//      falls; run is ignored while busy                      (filt.md "handshake", header)
//   T  one tap per edge: after `order` edges data_out is loaded and hold
//      rises again: hold = 0 exactly for the `order` cycles after a run
//                                                            (filt.md "handshake", header)
//   D  data_out = init_acc_val + sum_k c[k] * x[k], two's complement data
//      and coefficients when tc = 1, mod 2^data_out_width; data_out holds
//      its value between samples                             (filt.md "coefficients", header)
//   U  the result is undefined if tc or the coefficients change during a
//      computation                                           (filt.md "handshake")
//   R  rst_n asynchronous, active low: clears coefficients, samples and
//      data_out; hold = 1                                    (filt.md "rst_n", header)
// U is not assumed: a ghost flag records whether a coefficient shift or a
// tc change happened while busy (a shift at the run edge itself also counts,
// as in the spec model tests/spec/filt_ref.v), and D is only checked for a
// computation without one.
module DW_fir_seq_props #(parameter data_in_width = 8, parameter coef_width = 8,
                          parameter data_out_width = 16, parameter order = 6) (
  input                      clk, rst_n, coef_shift_en, tc, run,
  input [data_in_width-1:0]  data_in,
  input [coef_width-1:0]     coef_in,
  input [data_out_width-1:0] init_acc_val,
  input                      start, hold,
  input [data_out_width-1:0] data_out
);
  localparam integer DW = data_in_width, CW = coef_width, OW = data_out_width;

  reg          init = 1'b1;
  reg [order*CW-1:0] c = 0;          // K: ghost coefficient chain, c[k] = c[k*CW +: CW]
  reg [order*DW-1:0] x = 0;          // S: ghost sample line, x[k] = x[k*DW +: DW]
  reg [OW-1:0] acc0 = 0;             // S: captured init_acc_val
  reg [7:0]    left = 0;             // T: edges to go
  reg          st = 1'b0;            // S: run accepted at the last edge
  reg          tcs = 1'b0;           // U: tc of the computation
  reg          clean = 1'b1;         // U: no coefficient shift / tc change
  reg [OW-1:0] dg = 0;               // D: ghost data_out
  reg          dk = 1'b1;            // D: its value is defined
  reg          ld = 1'b0;            // D: data_out loaded at the last edge
  integer k;

  // D: the documented sum of the current ghost samples and coefficients
  // (the exact product of the DW- and CW-bit operands fits in PW bits; it is
  // then extended to OW bits, or truncated: the sum is mod 2^OW)
  localparam integer PW = DW + CW;
  function [OW-1:0] term(input [DW-1:0] xv, input [CW-1:0] cv, input t);
    reg [PW-1:0] xe, ce, pr;
    reg [OW+PW-1:0] pe;
    begin
      xe = t ? {{CW{xv[DW-1]}}, xv} : {{CW{1'b0}}, xv};
      ce = t ? {{DW{cv[CW-1]}}, cv} : {{DW{1'b0}}, cv};
      pr = xe * ce;
      pe = t ? {{OW{pr[PW-1]}}, pr} : {{OW{1'b0}}, pr};
      term = pe[OW-1:0];
    end
  endfunction
  wire busy = (left != 0);
  wire tce  = (left == order) ? tc : tcs;                    // U: tc read at the first tap edge
  reg [OW-1:0] sum;
  always @* begin
    sum = acc0;
    for (k = 0; k < order; k = k + 1) sum = sum + term(x[k*DW +: DW], c[k*CW +: CW], tce);
  end

  wire acc  = run && !busy;                                  // S: accepted run

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin                                        // R
      left <= 0; st <= 1'b0; dg <= 0; dk <= 1'b1; ld <= 1'b0;
      c <= 0; x <= 0;
    end else begin
      st <= acc;
      ld <= 1'b0;
      if (acc) begin                                         // S
        x <= (x << DW) | data_in; acc0 <= init_acc_val; left <= order;
        clean <= !coef_shift_en;                             // U
      end else if (busy) begin                               // T
        if (left == order) tcs <= tc;
        else if (tc != tcs) clean <= 1'b0;                   // U
        if (coef_shift_en) clean <= 1'b0;                    // U
        left <= left - 1'b1;
      end
      if (busy && left == 1) begin                           // D: the load edge
        dg <= sum; ld <= 1'b1;
        dk <= clean && !coef_shift_en && tc == tce;
      end
      if (coef_shift_en) begin                               // K
        c <= (c << CW) | coef_in;
      end
    end
  end

  always @(posedge clk) begin
    init <= 1'b0;
    if (init) assume(!rst_n);                                // start from reset
    if (!rst_n) begin                                        // R: asynchronous, visible at once
      assert(hold && !start && data_out == 0);
    end else if (!init) begin
      assert(hold == !busy);                                 // S, T
      assert(start == st);                                   // S
      if (dk) assert(data_out == dg);                        // D, R
      if (!ld && $past(rst_n)) assert(data_out == $past(data_out));  // D: holds between samples
    end
    // reachability (non-vacuity)
    cover(rst_n && ld && dk && data_out[OW-1] && $past(tce)); // a negative signed result
    cover(rst_n && busy && x[DW +: DW] != 0 && c != 0);     // an earlier sample in a computation
    cover(rst_n && busy && run);                             // run ignored while busy
    cover(rst_n && ld && !dk);                               // an undefined computation
    cover(rst_n && start && $past(ld));                      // back-to-back samples
  end
endmodule
