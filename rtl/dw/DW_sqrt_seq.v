// DW_sqrt_seq -- sequential (multi-cycle) integer square root.
//   root = floor(sqrt(a)); tc_mode = 1 takes the root of |a| (DW_sqrt's
//   library choice for negative a).
// Handshake (start, hold, complete, num_cyc, early_start, input_mode,
// output_mode, rst_mode): exactly as documented in DW_mult_seq.v.
// Architecture: digit-by-digit (restoring) square root, K = ceil(R /
// (num_cyc-1)) root bits per step, R = (width+1)/2.
module DW_sqrt_seq #(parameter width = 6, parameter tc_mode = 0,
                     parameter num_cyc = 3, parameter rst_mode = 0,
                     parameter input_mode = 1, parameter output_mode = 1,
                     parameter early_start = 0) (
  input                    clk,
  input                    rst_n,
  input                    hold,
  input                    start,
  input  [width-1:0]       a,
  output                   complete,
  output [(width+1)/2-1:0] root
);
  localparam integer R  = (width + 1) / 2;          // root bits
  localparam integer S  = num_cyc - 1;              // steps per operation
  localparam integer K  = (R + S - 1) / S;          // root bits per step
  localparam integer RX = S * K;
  localparam integer CW = $clog2(S + 1);
  localparam [0:0]   TC = (tc_mode != 0);
  localparam [CW-1:0] SC = S;

  reg [width-1:0] a_q;
  reg [R-1:0]     q, res_q;
  reg [R+1:0]     rem;
  reg [CW-1:0]    cnt;

  wire [width-1:0] a_op = (input_mode != 0) ? a_q : a;
  wire [CW-1:0]    c_in = start ? SC : cnt;
  wire [width-1:0] a_st = start ? a : a_op;
  wire [width-1:0] ua   = (TC & a_st[width-1]) ? (~a_st + 1'b1) : a_st;
  wire [2*RX-1:0]  x    = ua;                        // zero-extended
  wire [2*K-1:0]   chunk = x[(c_in-1)*2*K +: 2*K];

  wire [R+1:0] rm [0:K];
  wire [R-1:0] qq [0:K];
  assign rm[0] = start ? {(R+2){1'b0}} : rem;
  assign qq[0] = start ? {R{1'b0}} : q;
  genvar j;
  generate
    for (j = 0; j < K; j = j + 1) begin : g_row
      wire [R+3:0] t   = {rm[j], chunk[2*K-1-2*j -: 2]};
      wire [R+3:0] sub = {qq[j], 2'b01};
      wire [R+3:0] d   = t - sub;
      wire         ok  = ~d[R+3];
      wire [R+3:0] nr  = ok ? d : t;
      assign rm[j+1] = nr[R+1:0];
      wire [R:0]   qn  = {qq[j], ok};
      assign qq[j+1] = qn[R-1:0];
    end
  endgenerate

  wire busy = (cnt != 0);
  wire adv  = ~start & busy & ~hold;
  wire [width-1:0] a_d   = start ? a : a_q;
  wire [R-1:0]     q_d   = start ? ((early_start != 0) ? qq[K] : {R{1'b0}})
                         : (adv ? qq[K] : q);
  wire [R+1:0]     rem_d = start ? ((early_start != 0) ? rm[K] : {(R+2){1'b0}})
                         : (adv ? rm[K] : rem);
  wire [CW-1:0]    cnt_d = start ? ((early_start != 0) ? S - 1 : S)
                         : (adv ? cnt - 1'b1 : cnt);
  wire [R-1:0]     res_d = (adv && cnt == 1) ? qq[K] : res_q;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          a_q <= {width{1'b0}}; q <= {R{1'b0}}; rem <= {(R+2){1'b0}};
          cnt <= {CW{1'b0}}; res_q <= {R{1'b0}};
        end else begin
          a_q <= a_d; q <= q_d; rem <= rem_d; cnt <= cnt_d; res_q <= res_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          a_q <= {width{1'b0}}; q <= {R{1'b0}}; rem <= {(R+2){1'b0}};
          cnt <= {CW{1'b0}}; res_q <= {R{1'b0}};
        end else begin
          a_q <= a_d; q <= q_d; rem <= rem_d; cnt <= cnt_d; res_q <= res_d;
        end
    end
  endgenerate

  assign complete = ~busy;
  assign root     = (output_mode != 0) ? res_q : q;
endmodule
