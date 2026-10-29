// DW_fifoctl_s2_sf -- dual-clock FIFO controller with static flags, for an
// external RAM written on clk_push and read asynchronously (e.g.
// DW_ram_r_w_s_dff clocked by clk_push).
//   Pointers count 0 .. 2*depth-1. Each crosses to the other domain as a
//   Gray code: gray(p + OFF) ^ gray(OFF), OFF = 2^ceil(log2(depth)) - depth.
//   The window [OFF, OFF + 2*depth) of the reflected Gray code is cyclic
//   (its two ends differ only in the MSB), so every pointer step, the wrap
//   included, changes exactly one bit, for any depth; the XOR with gray(OFF)
//   makes the reset value 0.
//   pop_sync / push_sync = number of synchronizer flops carrying the push
//   pointer into clk_pop / the pop pointer into clk_push (values below 1 act
//   as 1).
//   Push side (clk_push), from n = wp - (pop pointer as seen by clk_push):
//     push_empty n == 0, push_ae n <= push_ae_lvl, push_hf n >= (depth+1)/2,
//     push_af n >= depth - push_af_lvl, push_full n == depth.
//     A push is accepted when !push_full; push_error = push while push_full.
//   Pop side (clk_pop), from n = (push pointer as seen by clk_pop) - rp, with
//     pop_ae_lvl / pop_af_lvl; a pop is accepted when !pop_empty,
//     pop_error = pop while pop_empty.
//   push_word_count / pop_word_count = the two views of n.
//   we_n = low in a cycle whose push is accepted; wr_addr / rd_addr = RAM
//   addresses of the next write / the oldest word.
//   err_mode 0: errors latched until reset; 1: that cycle only.
//   rst_mode 0: rst_n asynchronous; 1: synchronous, in each domain to its own
//   clock. tst_mode and test are accepted and ignored (no lock-up latches).
module DW_fifoctl_s2_sf #(parameter depth = 8, parameter push_ae_lvl = 2,
                          parameter push_af_lvl = 2, parameter pop_ae_lvl = 2,
                          parameter pop_af_lvl = 2, parameter err_mode = 0,
                          parameter push_sync = 2, parameter pop_sync = 2,
                          parameter rst_mode = 0, parameter tst_mode = 0) (
  input                                      clk_push,
  input                                      clk_pop,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      pop_req_n,
  output                                     we_n,
  output                                     push_empty,
  output                                     push_ae,
  output                                     push_hf,
  output                                     push_af,
  output                                     push_full,
  output                                     push_error,
  output                                     pop_empty,
  output                                     pop_ae,
  output                                     pop_hf,
  output                                     pop_af,
  output                                     pop_full,
  output                                     pop_error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr,
  output [$clog2(depth + 1)-1:0]             push_word_count,
  output [$clog2(depth + 1)-1:0]             pop_word_count,
  input                                      test
);
  localparam integer AW  = (depth > 1) ? $clog2(depth) : 1;
  localparam integer PW  = AW + 1;                 // pointer: 0 .. 2*depth-1
  localparam integer CW  = $clog2(depth + 1);
  localparam [PW-1:0] OFF  = (1 << AW) - depth;
  localparam [PW-1:0] GOFF = OFF ^ (OFF >> 1);
  localparam [PW-1:0] LAST = 2 * depth - 1;
  localparam integer NPU = (push_sync < 1) ? 1 : push_sync;
  localparam integer NPO = (pop_sync < 1) ? 1 : pop_sync;

  // ---- push domain -------------------------------------------------------
  reg  [PW-1:0]     wp, wcode;
  reg  [NPU*PW-1:0] rsync;                         // pop pointer, synchronized
  reg               push_err_q;
  // ---- pop domain --------------------------------------------------------
  reg  [PW-1:0]     rp, rcode;
  reg  [NPO*PW-1:0] wsync;                         // push pointer, synchronized
  reg               pop_err_q;

  // Decode the synchronized codes back to pointers.
  wire [PW-1:0] rg = rsync[NPU*PW-1 -: PW] ^ GOFF;
  wire [PW-1:0] wg = wsync[NPO*PW-1 -: PW] ^ GOFF;
  wire [PW-1:0] re, we_bin;
  genvar b;
  generate
    for (b = 0; b < PW; b = b + 1) begin : g_g2b
      assign re[b]     = ^(rg >> b);
      assign we_bin[b] = ^(wg >> b);
    end
  endgenerate
  wire [PW-1:0] rp_s = re - OFF;                    // pop pointer in clk_push
  wire [PW-1:0] wp_s = we_bin - OFF;                // push pointer in clk_pop

  // Word counts (pointers live modulo 2*depth).
  wire [PW-1:0] n_push = (wp >= rp_s) ? wp - rp_s : wp + 2 * depth - rp_s;
  wire [PW-1:0] n_pop  = (wp_s >= rp) ? wp_s - rp : wp_s + 2 * depth - rp;

  wire full_s  = (n_push == depth);
  wire empty_d = (n_pop == 0);
  wire push = ~push_req_n & ~full_s;
  wire pop  = ~pop_req_n & ~empty_d;

  wire [PW-1:0] wp_d = ~push ? wp : (wp == LAST) ? {PW{1'b0}} : wp + 1'b1;
  wire [PW-1:0] rp_d = ~pop  ? rp : (rp == LAST) ? {PW{1'b0}} : rp + 1'b1;
  wire [PW-1:0] wpo  = wp_d + OFF, rpo = rp_d + OFF;
  wire [PW-1:0] wcode_d = (wpo ^ (wpo >> 1)) ^ GOFF;
  wire [PW-1:0] rcode_d = (rpo ^ (rpo >> 1)) ^ GOFF;
  wire [(NPU+1)*PW-1:0] rcat = {rsync, rcode};
  wire [(NPO+1)*PW-1:0] wcat = {wsync, wcode};
  wire push_err_d = (~push_req_n & full_s)  | (err_mode == 0 && push_err_q);
  wire pop_err_d  = (~pop_req_n  & empty_d) | (err_mode == 0 && pop_err_q);

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk_push or negedge rst_n)
        if (!rst_n) begin
          wp <= {PW{1'b0}}; wcode <= {PW{1'b0}}; rsync <= {(NPU*PW){1'b0}}; push_err_q <= 1'b0;
        end else begin
          wp <= wp_d; wcode <= wcode_d; rsync <= rcat[NPU*PW-1:0]; push_err_q <= push_err_d;
        end
      always @(posedge clk_pop or negedge rst_n)
        if (!rst_n) begin
          rp <= {PW{1'b0}}; rcode <= {PW{1'b0}}; wsync <= {(NPO*PW){1'b0}}; pop_err_q <= 1'b0;
        end else begin
          rp <= rp_d; rcode <= rcode_d; wsync <= wcat[NPO*PW-1:0]; pop_err_q <= pop_err_d;
        end
    end else begin : g_sync
      always @(posedge clk_push)
        if (!rst_n) begin
          wp <= {PW{1'b0}}; wcode <= {PW{1'b0}}; rsync <= {(NPU*PW){1'b0}}; push_err_q <= 1'b0;
        end else begin
          wp <= wp_d; wcode <= wcode_d; rsync <= rcat[NPU*PW-1:0]; push_err_q <= push_err_d;
        end
      always @(posedge clk_pop)
        if (!rst_n) begin
          rp <= {PW{1'b0}}; rcode <= {PW{1'b0}}; wsync <= {(NPO*PW){1'b0}}; pop_err_q <= 1'b0;
        end else begin
          rp <= rp_d; rcode <= rcode_d; wsync <= wcat[NPO*PW-1:0]; pop_err_q <= pop_err_d;
        end
    end
  endgenerate

  assign we_n            = ~push;
  assign wr_addr         = (wp >= depth) ? wp - depth : wp;
  assign rd_addr         = (rp >= depth) ? rp - depth : rp;
  assign push_word_count = n_push[CW-1:0];
  assign pop_word_count  = n_pop[CW-1:0];
  assign push_empty      = (n_push == 0);
  assign push_ae         = (n_push <= push_ae_lvl);
  assign push_hf         = (n_push >= (depth + 1) / 2);
  assign push_af         = (n_push >= depth - push_af_lvl);
  assign push_full       = full_s;
  assign push_error      = push_err_q;
  assign pop_empty       = empty_d;
  assign pop_ae          = (n_pop <= pop_ae_lvl);
  assign pop_hf          = (n_pop >= (depth + 1) / 2);
  assign pop_af          = (n_pop >= depth - pop_af_lvl);
  assign pop_full        = (n_pop == depth);
  assign pop_error       = pop_err_q;
endmodule
