// DW_mult_seq -- sequential (multi-cycle) multiplier.
//   product = a * b, two's complement when tc_mode = 1.
// Handshake (library-defined; the public material gives the port names
// only):
//   start = 1 at a rising edge begins a new operation, aborting any
//     operation in progress (start has priority over hold).
//   hold = 1 freezes an operation in progress (no step at that edge).
//   complete = 1 when no operation is in progress. With hold low, an
//     operation started at edge t completes at edge t + num_cyc - 1
//     (early_start = 0) or t + num_cyc - 2 (early_start = 1, the first step
//     is done in the start cycle from the live a/b).
//   input_mode = 1: a and b are registered at the start edge.
//     input_mode = 0: a and b are read directly and must be held stable
//     until complete (and, with output_mode = 0, for as long as the
//     result is read).
//   output_mode = 1: product is a register, loaded when the operation
//     completes; it holds the last result (0 after reset) while a new one
//     is computed. output_mode = 0: product is the working register and is
//     valid only while complete = 1 after an operation.
//   rst_mode = 0: asynchronous reset; 1: synchronous (rst_n active low).
//     After reset complete = 1 and product = 0.
// Architecture: radix-2^K Horner recurrence, K = ceil(a_width/(num_cyc-1))
// bits of a per step, most significant chunk first (that chunk is signed
// when tc_mode = 1): acc <- acc * 2^K + chunk * b.
module DW_mult_seq #(parameter a_width = 3, parameter b_width = 3,
                     parameter tc_mode = 0, parameter num_cyc = 3,
                     parameter rst_mode = 0, parameter input_mode = 1,
                     parameter output_mode = 1, parameter early_start = 0) (
  input                        clk,
  input                        rst_n,
  input                        hold,
  input                        start,
  input  [a_width-1:0]         a,
  input  [b_width-1:0]         b,
  output                       complete,
  output [a_width+b_width-1:0] product
);
  localparam integer P  = a_width + b_width;
  localparam integer S  = num_cyc - 1;              // steps per operation
  localparam integer K  = (a_width + S - 1) / S;    // bits of a per step
  localparam integer AX = S * K;
  localparam integer CW = $clog2(S + 1);
  localparam [0:0]   TC = (tc_mode != 0);
  localparam [CW-1:0] SC = S;

  reg [a_width-1:0] a_q;
  reg [b_width-1:0] b_q;
  reg [P-1:0]       acc, res_q;
  reg [CW-1:0]      cnt;                            // steps still to do

  wire [a_width-1:0] a_op = (input_mode != 0) ? a_q : a;
  wire [b_width-1:0] b_op = (input_mode != 0) ? b_q : b;

  // One step. At a start edge (early_start) it works on the live operands.
  wire [CW-1:0]      c_in   = start ? SC : cnt;
  wire [a_width-1:0] a_st   = start ? a : a_op;
  wire [b_width-1:0] b_st   = start ? b : b_op;
  wire [P-1:0]       acc_in = start ? {P{1'b0}} : acc;
  wire [AX:0]        ax     = {{(AX-a_width+1){TC & a_st[a_width-1]}}, a_st};
  wire [K-1:0]       chunk  = ax[(c_in-1)*K +: K];
  wire               neg    = TC & (c_in == S) & chunk[K-1];
  wire [P-1:0]       bx     = {{(P-b_width){TC & b_st[b_width-1]}}, b_st};
  wire [P-1:0]       pp     = chunk * bx;
  wire [P-1:0]       step   = (acc_in << K) + pp - (neg ? (bx << K) : {P{1'b0}});

  wire busy = (cnt != 0);
  wire adv  = ~start & busy & ~hold;
  wire [a_width-1:0] a_d   = start ? a : a_q;
  wire [b_width-1:0] b_d   = start ? b : b_q;
  wire [P-1:0]       acc_d = start ? ((early_start != 0) ? step : {P{1'b0}})
                           : (adv ? step : acc);
  wire [CW-1:0]      cnt_d = start ? ((early_start != 0) ? S - 1 : S)
                           : (adv ? cnt - 1'b1 : cnt);
  wire [P-1:0]       res_d = (adv && cnt == 1) ? step : res_q;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}};
          acc <= {P{1'b0}}; res_q <= {P{1'b0}}; cnt <= {CW{1'b0}};
        end else begin
          a_q <= a_d; b_q <= b_d; acc <= acc_d; res_q <= res_d; cnt <= cnt_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}};
          acc <= {P{1'b0}}; res_q <= {P{1'b0}}; cnt <= {CW{1'b0}};
        end else begin
          a_q <= a_d; b_q <= b_d; acc <= acc_d; res_q <= res_d; cnt <= cnt_d;
        end
    end
  endgenerate

  assign complete = ~busy;
  assign product  = (output_mode != 0) ? res_q : acc;
endmodule
