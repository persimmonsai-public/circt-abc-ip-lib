// DW_div_seq -- sequential (multi-cycle) divider.
//   quotient = a / b rounded toward zero, remainder takes a's sign (Verilog
//   `/` and `%`); two's complement when tc_mode = 1. divide_by_0 = (b == 0);
//   the outputs on divide by zero are DW_div's library choice (quotient all
//   ones, or saturated by a's sign when tc_mode = 1; remainder = a's low
//   bits).
// Handshake (start, hold, complete, num_cyc, early_start, input_mode,
// output_mode, rst_mode): exactly as documented in DW_mult_seq.v. With
// output_mode = 1 all three result outputs are registers (0 after reset).
// Architecture: restoring division of |a| by |b|, K = ceil(a_width /
// (num_cyc-1)) quotient bits per step, then the sign fix-up.
module DW_div_seq #(parameter a_width = 3, parameter b_width = 3,
                    parameter tc_mode = 0, parameter num_cyc = 3,
                    parameter rst_mode = 0, parameter input_mode = 1,
                    parameter output_mode = 1, parameter early_start = 0) (
  input                clk,
  input                rst_n,
  input                hold,
  input                start,
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output               complete,
  output               divide_by_0,
  output [a_width-1:0] quotient,
  output [b_width-1:0] remainder
);
  localparam integer S  = num_cyc - 1;              // steps per operation
  localparam integer K  = (a_width + S - 1) / S;    // quotient bits per step
  localparam integer AX = S * K;
  localparam integer CW = $clog2(S + 1);
  localparam [0:0]   TC = (tc_mode != 0);
  localparam [CW-1:0] SC = S;

  reg [a_width-1:0] a_q, q, quo_q;
  reg [b_width-1:0] b_q, rem_q;
  reg [b_width:0]   r;
  reg               dz_q;
  reg [CW-1:0]      cnt;

  wire [a_width-1:0] a_op = (input_mode != 0) ? a_q : a;
  wire [b_width-1:0] b_op = (input_mode != 0) ? b_q : b;

  // One step on |a|, |b| (live operands at an early-start edge).
  wire [CW-1:0]      c_in = start ? SC : cnt;
  wire [a_width-1:0] a_st = start ? a : a_op;
  wire [b_width-1:0] b_st = start ? b : b_op;
  wire [a_width-1:0] ua   = (TC & a_st[a_width-1]) ? (~a_st + 1'b1) : a_st;
  wire [b_width-1:0] ub   = (TC & b_st[b_width-1]) ? (~b_st + 1'b1) : b_st;
  wire [AX-1:0]      ux   = ua;                      // zero-extended
  wire [K-1:0]       chunk = ux[(c_in-1)*K +: K];
  wire [b_width:0]   rr [0:K];
  wire [K-1:0]       qb;
  assign rr[0] = start ? {(b_width+1){1'b0}} : r;
  genvar j;
  generate
    for (j = 0; j < K; j = j + 1) begin : g_row
      wire [b_width+1:0] t  = {rr[j], chunk[K-1-j]};
      wire [b_width+1:0] d  = t - {2'b00, ub};
      assign qb[K-1-j] = ~d[b_width+1];
      wire [b_width+1:0] nr = d[b_width+1] ? t : d;
      assign rr[j+1] = nr[b_width:0];
    end
  endgenerate
  wire [a_width+K-1:0] qcat   = {(start ? {a_width{1'b0}} : q), qb};
  wire [a_width-1:0]   q_step = qcat[a_width-1:0];
  wire [b_width:0]     r_step = rr[K];

  // Sign fix-up and divide-by-zero outputs (from the step result when the
  // outputs are registered, from the working registers otherwise).
  wire [a_width-1:0] fq = (output_mode != 0) ? q_step : q;
  wire [b_width-1:0] fr = (output_mode != 0) ? r_step[b_width-1:0] : r[b_width-1:0];
  wire a_neg = TC & a_op[a_width-1];
  wire b_neg = TC & b_op[b_width-1];
  wire dz    = (b_op == {b_width{1'b0}});
  wire [a_width-1:0] q_s  = (a_neg ^ b_neg) ? (~fq + 1'b1) : fq;
  wire [b_width-1:0] r_s  = a_neg ? (~fr + 1'b1) : fr;
  wire [a_width-1:0] q_dz = TC ? (a_neg ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}})
                               : {a_width{1'b1}};
  wire [a_width+b_width-1:0] a_ext = {{b_width{a_neg}}, a_op};
  wire [a_width-1:0] f_quo = dz ? q_dz : q_s;
  wire [b_width-1:0] f_rem = dz ? a_ext[b_width-1:0] : r_s;

  wire busy = (cnt != 0);
  wire adv  = ~start & busy & ~hold;
  wire fin  = adv && (cnt == 1);
  wire [a_width-1:0] a_d   = start ? a : a_q;
  wire [b_width-1:0] b_d   = start ? b : b_q;
  wire [a_width-1:0] q_d   = start ? ((early_start != 0) ? q_step : {a_width{1'b0}})
                           : (adv ? q_step : q);
  wire [b_width:0]   r_d   = start ? ((early_start != 0) ? r_step : {(b_width+1){1'b0}})
                           : (adv ? r_step : r);
  wire [CW-1:0]      cnt_d = start ? ((early_start != 0) ? S - 1 : S)
                           : (adv ? cnt - 1'b1 : cnt);
  wire [a_width-1:0] quo_d = fin ? f_quo : quo_q;
  wire [b_width-1:0] rem_d = fin ? f_rem : rem_q;
  wire               dz_d  = fin ? dz : dz_q;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}};
          q <= {a_width{1'b0}}; r <= {(b_width+1){1'b0}}; cnt <= {CW{1'b0}};
          quo_q <= {a_width{1'b0}}; rem_q <= {b_width{1'b0}}; dz_q <= 1'b0;
        end else begin
          a_q <= a_d; b_q <= b_d; q <= q_d; r <= r_d; cnt <= cnt_d;
          quo_q <= quo_d; rem_q <= rem_d; dz_q <= dz_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}};
          q <= {a_width{1'b0}}; r <= {(b_width+1){1'b0}}; cnt <= {CW{1'b0}};
          quo_q <= {a_width{1'b0}}; rem_q <= {b_width{1'b0}}; dz_q <= 1'b0;
        end else begin
          a_q <= a_d; b_q <= b_d; q <= q_d; r <= r_d; cnt <= cnt_d;
          quo_q <= quo_d; rem_q <= rem_d; dz_q <= dz_d;
        end
    end
  endgenerate

  assign complete    = ~busy;
  assign quotient    = (output_mode != 0) ? quo_q : f_quo;
  assign remainder   = (output_mode != 0) ? rem_q : f_rem;
  assign divide_by_0 = (output_mode != 0) ? dz_q  : dz;
endmodule
