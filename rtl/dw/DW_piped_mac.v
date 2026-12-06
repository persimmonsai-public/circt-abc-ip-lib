// DW_piped_mac -- pipelined multiply-accumulate with pipeline management.
//   An operation is launched with launch = 1 and carries a, b, clr_acc_n
//   and launch_id. It passes through N = (number of 1 bits in pipe_reg)
//   pipeline registers and is then accumulated:
//     acc <= (clr_acc_n ? acc : 0) + a * b      (clr_acc_n as launched)
//   a * b is two's complement when tc = 1 (sign-extended to acc_width),
//   the sum is mod 2^acc_width. acc holds its value between operations.
//   The accumulator is the last of the N + 1 pipeline stages, managed as
//   DW_lp_pipe_mgr: arrive = acc holds a result not yet pushed, arrive_id
//   its launch_id, push_out_n = 0 when it is pushed (accept_n = 0); while
//   it is not accepted the operations behind it wait (pipe_full, pipe_ovf,
//   pipe_census as DW_lp_pipe_mgr, the census zero-extended to 3 bits).
//   no_pm = 1: no flow control; accept_n is ignored (every result is pushed
//   as it arrives), so the pipeline never stalls and pipe_full = 0.
//   rst_n: asynchronous, init_n: synchronous, both active low; both empty
//   the pipeline and clear acc.
//   op_iso_mode is accepted and ignored (no functional effect).
// Architecture: the N registers hold the operands (DW_pl_reg driven by the
// manager's enables), the multiplier and adder sit before acc. circt-abc
// does not retime by default, so the pipe_reg bits only set the latency; which
// register position each bit names makes no functional difference.
module DW_piped_mac #(parameter a_width = 8, parameter b_width = 8,
                      parameter acc_width = 16, parameter tc = 0,
                      parameter pipe_reg = 0, parameter id_width = 1,
                      parameter no_pm = 0, parameter op_iso_mode = 0) (
  input                  clk,
  input                  rst_n,
  input                  init_n,
  input                  clr_acc_n,
  input  [a_width-1:0]   a,
  input  [b_width-1:0]   b,
  output [acc_width-1:0] acc,
  input                  launch,
  input  [id_width-1:0]  launch_id,
  output                 pipe_full,
  output                 pipe_ovf,
  input                  accept_n,
  output                 arrive,
  output [id_width-1:0]  arrive_id,
  output                 push_out_n,
  output [2:0]           pipe_census
);
  localparam integer N  = (pipe_reg & 1) + ((pipe_reg >> 1) & 1) + ((pipe_reg >> 2) & 1);
  localparam integer S  = N + 1;
  localparam integer CW = $clog2(S + 1);
  localparam integer P  = a_width + b_width;
  localparam integer W  = 1 + a_width + b_width;          // {clr_acc_n, a, b}

  wire [S-1:0]  en;
  wire [CW-1:0] census;
  cip_lp_pipe #(S, id_width, 0) u_pm (
    .clk(clk), .rst_n(rst_n), .init_n(init_n), .launch(launch), .launch_id(launch_id),
    .pipe_full(pipe_full), .pipe_ovf(pipe_ovf), .pipe_en_bus(en),
    .accept_n(accept_n & (no_pm == 0)), .arrive(arrive), .arrive_id(arrive_id),
    .push_out_n(push_out_n), .pipe_census(census));
  assign pipe_census = census;

  // operands through the N registers (N = 0: wires)
  wire [W-1:0] op;
  generate
    if (N == 0) begin : g_nopipe
      assign op = {clr_acc_n, a, b};
    end else begin : g_pipe
      DW_pl_reg #(W, 0, S, 0, 0) u_ops (
        .clk(clk), .rst_n(rst_n), .enable(en[N-1:0]), .data_in({clr_acc_n, a, b}),
        .data_out(op));
    end
  endgenerate

  wire [P-1:0] p;
  DW02_mult #(a_width, b_width) u_mult (
    .A(op[P-1:b_width]), .B(op[b_width-1:0]), .TC(tc != 0), .PRODUCT(p));
  localparam integer XW = (acc_width > P) ? acc_width : P;
  wire [XW:0] px = {{(XW-P+1){(tc != 0) & p[P-1]}}, p};

  reg  [acc_width-1:0] acc_q;
  wire [acc_width-1:0] base = op[W-1] ? acc_q : {acc_width{1'b0}};
  wire [acc_width-1:0] sum  = base + px[acc_width-1:0];
  always @(posedge clk or negedge rst_n)
    if (!rst_n)       acc_q <= {acc_width{1'b0}};
    else if (!init_n) acc_q <= {acc_width{1'b0}};
    else if (en[N])   acc_q <= sum;
  assign acc = acc_q;
endmodule
