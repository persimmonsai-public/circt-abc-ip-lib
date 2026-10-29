// cip_addsub_seq -- internal helper (carries no vendor name) behind
// CW_add_seq (sub = 0: res = a + b) and CW_sub_seq (sub = 1: res = a - b).
// Unsigned, modulo 2^a_width: b is zero-extended or truncated to a_width
// bits, and there is no carry/borrow output (the interfaces have none).
// Handshake as DW_mult_seq (start/hold/complete, input_mode, output_mode,
// early_start, rst_mode 0 = async / 1 = sync); see that file.
// Architecture: K = ceil(a_width/(num_cyc-1)) bits per step, least
// significant chunk first, with a carry register between steps (for
// subtraction: a + ~b + 1, carry starting at 1).
module cip_addsub_seq #(parameter a_width = 3, parameter b_width = 3,
                        parameter num_cyc = 3, parameter rst_mode = 0,
                        parameter input_mode = 1, parameter output_mode = 1,
                        parameter early_start = 0, parameter sub = 0) (
  input                clk,
  input                rst_n,
  input                hold,
  input                start,
  input  [a_width-1:0] a,
  input  [b_width-1:0] b,
  output               complete,
  output [a_width-1:0] res
);
  localparam integer S  = num_cyc - 1;              // steps per operation
  localparam integer K  = (a_width + S - 1) / S;    // bits per step
  localparam integer AX = S * K;
  localparam integer CW = $clog2(S + 1);
  localparam [CW-1:0] SC = S;
  localparam [0:0]   SUB = (sub != 0);

  reg [a_width-1:0] a_q, acc, res_q;
  reg [b_width-1:0] b_q;
  reg               cy;
  reg [CW-1:0]      cnt;                            // steps still to do

  wire [a_width-1:0] a_op = (input_mode != 0) ? a_q : a;
  wire [b_width-1:0] b_op = (input_mode != 0) ? b_q : b;

  // b at a_width bits (zero-extended or truncated), inverted to subtract
  wire [a_width+b_width-1:0] bz = {{a_width{1'b0}}, b};
  wire [a_width+b_width-1:0] bqz = {{a_width{1'b0}}, b_op};

  // One step. At a start edge (early_start) it works on the live operands.
  wire [CW-1:0]      c_in   = start ? SC : cnt;
  wire [a_width-1:0] a_st   = start ? a : a_op;
  wire [a_width-1:0] b_st   = (start ? bz[a_width-1:0] : bqz[a_width-1:0]) ^ {a_width{SUB}};
  wire [a_width-1:0] acc_in = start ? {a_width{1'b0}} : acc;
  wire               cy_in  = start ? SUB : cy;
  wire [AX:0]        ax     = {{(AX-a_width+1){1'b0}}, a_st};
  wire [AX:0]        bx     = {{(AX-a_width+1){1'b0}}, b_st};
  wire [CW-1:0]      idx    = SC - c_in;            // chunk number, 0 = LSB
  wire [K:0]         csum   = ax[idx*K +: K] + bx[idx*K +: K] + cy_in;
  wire [AX-1:0]      ins    = {{(AX-K){1'b0}}, csum[K-1:0]} << (idx * K);
  wire [AX-1:0]      keep   = ~({{(AX-K){1'b0}}, {K{1'b1}}} << (idx * K));
  wire [AX:0]        accx   = {{(AX-a_width+1){1'b0}}, acc_in};
  wire [AX-1:0]      stepx  = (accx[AX-1:0] & keep) | ins;
  wire [a_width-1:0] step   = stepx[a_width-1:0];

  wire busy = (cnt != 0);
  wire adv  = ~start & busy & ~hold;
  wire [a_width-1:0] a_d   = start ? a : a_q;
  wire [b_width-1:0] b_d   = start ? b : b_q;
  wire [a_width-1:0] acc_d = start ? ((early_start != 0) ? step : {a_width{1'b0}})
                           : (adv ? step : acc);
  wire               cy_d  = start ? ((early_start != 0) ? csum[K] : SUB)
                           : (adv ? csum[K] : cy);
  wire [CW-1:0]      cnt_d = start ? ((early_start != 0) ? S - 1 : S)
                           : (adv ? cnt - 1'b1 : cnt);
  wire [a_width-1:0] res_d = (adv && cnt == 1) ? step : res_q;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}}; acc <= {a_width{1'b0}};
          res_q <= {a_width{1'b0}}; cy <= 1'b0; cnt <= {CW{1'b0}};
        end else begin
          a_q <= a_d; b_q <= b_d; acc <= acc_d; res_q <= res_d; cy <= cy_d; cnt <= cnt_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          a_q <= {a_width{1'b0}}; b_q <= {b_width{1'b0}}; acc <= {a_width{1'b0}};
          res_q <= {a_width{1'b0}}; cy <= 1'b0; cnt <= {CW{1'b0}};
        end else begin
          a_q <= a_d; b_q <= b_d; acc <= acc_d; res_q <= res_d; cy <= cy_d; cnt <= cnt_d;
        end
    end
  endgenerate

  assign complete = ~busy;
  assign res      = (output_mode != 0) ? res_q : acc;
endmodule
