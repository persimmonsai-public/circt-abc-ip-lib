// Reference models for the low-power family (doc/families/lp.md), compared
// cycle by cycle with the implementation by random simulation. Written
// differently from the RTL: procedural scans over per-stage arrays instead
// of generate loops over packed vectors.

// DW_lp_pipe_mgr: one pass from the output stage back to stage 0 decides
// which stages move ("free" = the stage below may load into this one).
module DW_lp_pipe_mgr_ref #(parameter stages = 2, parameter id_width = 2) (
  input clk, rst_n, init_n, launch, input [id_width-1:0] launch_id,
  output reg pipe_full, output reg pipe_ovf, output reg [stages-1:0] pipe_en_bus,
  input accept_n, output arrive, output [id_width-1:0] arrive_id, output push_out_n,
  output reg [$clog2(stages+1)-1:0] pipe_census);
  reg full [0:stages-1];
  reg [id_width-1:0] tag [0:stages-1];
  reg free, below;
  integer k;
  assign arrive     = full[stages-1];
  assign arrive_id  = tag[stages-1];
  assign push_out_n = !(full[stages-1] && !accept_n);
  always @* begin
    free = full[stages-1] ? !accept_n : 1'b1;      // can the output stage load?
    for (k = stages - 1; k >= 0; k = k - 1) begin
      below = (k == 0) ? launch : full[k-1];
      pipe_en_bus[k] = below && free;
      // stage k - 1 may load if it is empty or moves into stage k now
      if (k > 0) free = !full[k-1] || pipe_en_bus[k];
    end
    pipe_full = !free;                              // free is now stage 0's
    pipe_ovf  = launch && pipe_full;
    pipe_census = 0;
    for (k = 0; k < stages; k = k + 1) pipe_census = pipe_census + full[k];
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n) for (k = 0; k < stages; k = k + 1) begin full[k] <= 0; tag[k] <= 0; end
    else begin
      for (k = 0; k < stages; k = k + 1) begin
        if (pipe_en_bus[k]) begin
          full[k] <= init_n;
          tag[k]  <= (k == 0) ? launch_id : tag[k-1];
        end else if (full[k] && (k == stages - 1 ? !accept_n : pipe_en_bus[(k + 1) % stages]))
          full[k] <= 1'b0;
        else if (!init_n)
          full[k] <= 1'b0;
      end
    end
endmodule

// DW_piped_mac: N = popcount(pipe_reg) operand stages plus the accumulator
// stage, moved by the same backward scan as DW_lp_pipe_mgr_ref; the model
// keeps each operation's operands and multiplies with Verilog operators
// when it reaches the accumulator. no_pm = 1 reads accept_n as 0.
module DW_piped_mac_ref #(parameter a_width = 8, parameter b_width = 8,
                          parameter acc_width = 16, parameter tc = 0,
                          parameter pipe_reg = 0, parameter id_width = 1,
                          parameter no_pm = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, init_n, clr_acc_n, input [a_width-1:0] a, input [b_width-1:0] b,
  output reg [acc_width-1:0] acc, input launch, input [id_width-1:0] launch_id,
  output reg pipe_full, output reg pipe_ovf, input accept_n,
  output arrive, output [id_width-1:0] arrive_id, output push_out_n,
  output reg [2:0] pipe_census);
  localparam integer S = 1 + pipe_reg[0] + pipe_reg[1] + pipe_reg[2];
  localparam integer P = a_width + b_width + acc_width;
  wire acc_n = (no_pm != 0) ? 1'b0 : accept_n;
  reg full [0:S-1];
  reg [id_width-1:0] tag [0:S-1];
  reg [a_width-1:0] oa [0:S-1];
  reg [b_width-1:0] ob [0:S-1];
  reg oc [0:S-1];
  reg free, below;
  reg [S-1:0] go;
  reg signed [P-1:0] x, y;
  reg [P-1:0] sum;
  integer k;
  assign arrive     = full[S-1];
  assign arrive_id  = tag[S-1];
  assign push_out_n = !(full[S-1] && !acc_n);
  always @* begin
    free = full[S-1] ? !acc_n : 1'b1;
    for (k = S - 1; k >= 0; k = k - 1) begin
      below = (k == 0) ? launch : full[k-1];
      go[k] = below && free;
      if (k > 0) free = !full[k-1] || go[k];
    end
    pipe_full = !free;
    pipe_ovf  = launch && pipe_full;
    pipe_census = 0;
    for (k = 0; k < S; k = k + 1) pipe_census = pipe_census + full[k];
    // the operation entering the accumulator: from stage S-2, or the launch
    if (S == 1) begin
      x = tc ? $signed(a) : $signed({1'b0, a});
      y = tc ? $signed(b) : $signed({1'b0, b});
      sum = (clr_acc_n ? acc : 0) + x * y;
    end else begin
      x = tc ? $signed(oa[S-2]) : $signed({1'b0, oa[S-2]});
      y = tc ? $signed(ob[S-2]) : $signed({1'b0, ob[S-2]});
      sum = (oc[S-2] ? acc : 0) + x * y;
    end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      acc <= 0;
      for (k = 0; k < S; k = k + 1) begin full[k] <= 0; tag[k] <= 0; end
    end else begin
      if (!init_n) acc <= 0; else if (go[S-1]) acc <= sum[acc_width-1:0];
      for (k = 0; k < S; k = k + 1) begin
        if (go[k]) begin
          full[k] <= init_n;
          tag[k]  <= (k == 0) ? launch_id : tag[k-1];
          oa[k]   <= (k == 0) ? a : oa[k-1];
          ob[k]   <= (k == 0) ? b : ob[k-1];
          oc[k]   <= (k == 0) ? clr_acc_n : oc[k-1];
        end else if (full[k] && (k == S - 1 ? !acc_n : go[(k + 1) % S]))
          full[k] <= 1'b0;
        else if (!init_n)
          full[k] <= 1'b0;
      end
    end
endmodule

// lp_piped_ref: the managed pipeline of the DW_lp_piped_* models. The
// *operands* (W bits) travel through R = in_reg + stages - 1 + out_reg
// stages (R = 0: the launch is the output stage); the block models compute
// from what arrives. o is X while arrive = 0 (results undefined there).
module lp_piped_ref #(parameter W = 8, parameter id_width = 8, parameter R = 1,
                      parameter rst_mode = 0, parameter no_pm = 0) (
  input clk, rst_n, input [W-1:0] d, output [W-1:0] o,
  input launch, input [id_width-1:0] launch_id, output reg pipe_full, output reg pipe_ovf,
  input accept_n_in, output arrive, output [id_width-1:0] arrive_id, output push_out_n,
  output reg [31:0] pipe_census);
  wire accept_n = no_pm ? 1'b0 : accept_n_in;       // no_pm: never stall
  localparam integer S = (R > 0) ? R : 1;
  reg full [0:S-1];
  reg [id_width-1:0] tag [0:S-1];
  reg [W-1:0] dat [0:S-1];
  reg free, below;
  reg [S-1:0] go;
  integer k;
  wire out_full = (R == 0) ? launch : full[S-1];
  assign arrive     = out_full;
  assign arrive_id  = (R == 0) ? launch_id : tag[S-1];
  assign push_out_n = !(out_full && !accept_n);
  assign o          = !out_full ? {W{1'bx}} : (R == 0) ? d : dat[S-1];
  always @* begin
    pipe_census = 0;
    if (R == 0) begin
      go = 0;
      pipe_full = accept_n;
    end else begin
      free = full[S-1] ? !accept_n : 1'b1;
      for (k = S - 1; k >= 0; k = k - 1) begin
        below = (k == 0) ? launch : full[k-1];
        go[k] = below && free;
        if (k > 0) free = !full[k-1] || go[k];
      end
      pipe_full = !free;
      for (k = 0; k < S; k = k + 1) pipe_census = pipe_census + full[k];
    end
    pipe_ovf = launch && pipe_full;
  end
  task clr; for (k = 0; k < S; k = k + 1) begin full[k] <= 0; tag[k] <= 0; end endtask
  task step;
    for (k = 0; k < S; k = k + 1)
      if (go[k]) begin
        full[k] <= 1'b1;
        tag[k]  <= (k == 0) ? launch_id : tag[k-1];
        dat[k]  <= (k == 0) ? d : dat[k-1];
      end else if (full[k] && (k == S - 1 ? !accept_n : go[(k + 1) % S]))
        full[k] <= 1'b0;
  endtask
  generate
    if (R > 0 && rst_mode == 0) begin : g_a
      always @(posedge clk or negedge rst_n) if (!rst_n) clr; else step;
    end else if (R > 0) begin : g_s
      always @(posedge clk) if (!rst_n) clr; else step;
    end
  endgenerate
endmodule

`define LP_HS_PORTS input launch, input [id_width-1:0] launch_id, output pipe_full, \
  output pipe_ovf, input accept_n, output arrive, output [id_width-1:0] arrive_id, \
  output push_out_n, output [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0] pipe_census
`define LP_HS_CONN .launch(launch), .launch_id(launch_id), .pipe_full(pipe_full), \
  .pipe_ovf(pipe_ovf), .accept_n_in(accept_n), .arrive(arrive), .arrive_id(arrive_id), \
  .push_out_n(push_out_n), .pipe_census(cen)

module DW_lp_piped_mult_ref #(parameter a_width = 8, parameter b_width = 8, parameter id_width = 8,
                              parameter in_reg = 0, parameter stages = 2, parameter out_reg = 0,
                              parameter tc_mode = 0, parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, input [a_width-1:0] a, input [b_width-1:0] b,
  output [a_width+b_width-1:0] product, `LP_HS_PORTS);
  localparam integer P = a_width + b_width;
  wire [P-1:0] o; wire [31:0] cen;
  lp_piped_ref #(P, id_width, in_reg + stages - 1 + out_reg, rst_mode) u (
    .clk(clk), .rst_n(rst_n), .d({a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire signed [P+1:0] x = tc_mode ? $signed(o[P-1:b_width]) : $signed({1'b0, o[P-1:b_width]});
  wire signed [P+1:0] y = tc_mode ? $signed(o[b_width-1:0]) : $signed({1'b0, o[b_width-1:0]});
  wire signed [P+1:0] m = x * y;
  assign product = m[P-1:0];
endmodule

module DW_lp_piped_div_ref #(parameter a_width = 8, parameter b_width = 8, parameter id_width = 8,
                             parameter in_reg = 0, parameter stages = 2, parameter out_reg = 0,
                             parameter tc_mode = 0, parameter rst_mode = 0, parameter rem_mode = 1,
                             parameter op_iso_mode = 0) (
  input clk, rst_n, input [a_width-1:0] a, input [b_width-1:0] b,
  output reg [a_width-1:0] quotient, output reg [b_width-1:0] remainder, output div_by_0,
  `LP_HS_PORTS);
  localparam integer P = a_width + b_width;
  wire [P-1:0] o; wire [31:0] cen;
  lp_piped_ref #(P, id_width, in_reg + stages - 1 + out_reg, rst_mode) u (
    .clk(clk), .rst_n(rst_n), .d({a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire [a_width-1:0] oa = o[P-1:b_width];
  wire [b_width-1:0] ob = o[b_width-1:0];
  assign div_by_0 = (ob == 0);                     // X propagates while !arrive
  reg signed [63:0] sa, sb, q, r, m;
  always @* begin
    sa = tc_mode ? $signed(oa) : $signed({1'b0, oa});
    sb = tc_mode ? $signed(ob) : $signed({1'b0, ob});
    if (^o === 1'bx) begin quotient = {a_width{1'bx}}; remainder = {b_width{1'bx}}; end
    else if (sb == 0) begin
      quotient = tc_mode ? (sa < 0 ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}})
                         : {a_width{1'b1}};
      remainder = sa[b_width-1:0];
    end else begin
      q = sa / sb; r = sa % sb;
      m = (r != 0 && ((r < 0) != (sb < 0))) ? r + sb : r;
      quotient = q[a_width-1:0];
      remainder = rem_mode ? r[b_width-1:0] : m[b_width-1:0];
    end
  end
endmodule

module DW_lp_piped_sqrt_ref #(parameter width = 8, parameter id_width = 8, parameter in_reg = 0,
                              parameter stages = 2, parameter out_reg = 0, parameter tc_mode = 0,
                              parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, input [width-1:0] a, output reg [(width+1)/2-1:0] root, `LP_HS_PORTS);
  localparam integer H = (width + 1) / 2;
  wire [width-1:0] o; wire [31:0] cen;
  lp_piped_ref #(width, id_width, in_reg + stages - 1 + out_reg, rst_mode) u (
    .clk(clk), .rst_n(rst_n), .d(a), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  reg [width:0] mag;
  integer t;
  always @* begin                                    // largest t with t*t <= |a|
    mag = (tc_mode && o[width-1]) ? (0 - {o[width-1], o}) : {1'b0, o};
    root = 0;
    if (^o === 1'bx) root = {H{1'bx}};
    else for (t = 0; t < (1 << H); t = t + 1) if (t * t <= mag) root = t;
  end
endmodule

module DW_lp_piped_prod_sum_ref #(parameter a_width = 8, parameter b_width = 8, parameter num_inputs = 2,
                                  parameter sum_width = 17, parameter id_width = 8, parameter in_reg = 0,
                                  parameter stages = 2, parameter out_reg = 0, parameter tc_mode = 0,
                                  parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input clk, rst_n, input [a_width*num_inputs-1:0] a, input [b_width*num_inputs-1:0] b,
  output [sum_width-1:0] sum, `LP_HS_PORTS);
  localparam integer BW = b_width * num_inputs, P = a_width * num_inputs + BW;   // o = {a, b}
  localparam integer XW = a_width + b_width + sum_width + 8;
  wire [P-1:0] o; wire [31:0] cen;
  lp_piped_ref #(P, id_width, in_reg + stages - 1 + out_reg, rst_mode) u (
    .clk(clk), .rst_n(rst_n), .d({a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  reg signed [XW-1:0] acc, x, y;
  integer i;
  always @* begin
    acc = 0;
    for (i = 0; i < num_inputs; i = i + 1) begin
      x = tc_mode ? $signed(o[BW + i*a_width +: a_width]) : $signed({1'b0, o[BW + i*a_width +: a_width]});
      y = tc_mode ? $signed(o[i*b_width +: b_width]) : $signed({1'b0, o[i*b_width +: b_width]});
      acc = acc + x * y;
    end
  end
  assign sum = acc[sum_width-1:0];
endmodule

// ---------------------------------------------- managed pipelined FP blocks
// The operands (and rnd) travel through lp_piped_ref; the arithmetic at
// the output is the combinational DW_fp_* block, whose own spec check
// (flow/hooks/fp.py, exact reference) is separate. These models therefore
// check the pipeline and its flow control, not the arithmetic again.

module DW_lp_piped_fp_mult_ref #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter op_iso_mode = 0, parameter id_width = 8, parameter in_reg = 0, parameter stages = 4,
  parameter out_reg = 0, parameter no_pm = 1, parameter rst_mode = 0) (
  input clk, rst_n, input [sig_width+exp_width:0] a, input [sig_width+exp_width:0] b, input [2:0] rnd,
  output [sig_width+exp_width:0] z, output [7:0] status, `LP_HS_PORTS);
  localparam integer F = sig_width + exp_width + 1;
  localparam integer W = 2 * F + 3;
  wire [W-1:0] o; wire [31:0] cen;
  lp_piped_ref #(W, id_width, in_reg + stages - 1 + out_reg, rst_mode, no_pm) u (
    .clk(clk), .rst_n(rst_n), .d({rnd, a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire [F-1:0] oa = o[1*F +: F];
  wire [F-1:0] ob = o[0*F +: F];
  wire [2:0] orn = o[W-1 -: 3];
  wire [F-1:0] zz; wire [7:0] ss;
  DW_fp_mult #(sig_width, exp_width, ieee_compliance) u_core (.a(oa), .b(ob), .rnd(orn), .z(zz), .status(ss));
  assign z = arrive ? zz : {F{1'bx}};
  assign status = arrive ? ss : 8'bx;
endmodule

module DW_lp_piped_fp_add_ref #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter op_iso_mode = 0, parameter id_width = 8, parameter in_reg = 0, parameter stages = 4,
  parameter out_reg = 0, parameter no_pm = 1, parameter rst_mode = 0) (
  input clk, rst_n, input [sig_width+exp_width:0] a, input [sig_width+exp_width:0] b, input [2:0] rnd,
  output [sig_width+exp_width:0] z, output [7:0] status, `LP_HS_PORTS);
  localparam integer F = sig_width + exp_width + 1;
  localparam integer W = 2 * F + 3;
  wire [W-1:0] o; wire [31:0] cen;
  lp_piped_ref #(W, id_width, in_reg + stages - 1 + out_reg, rst_mode, no_pm) u (
    .clk(clk), .rst_n(rst_n), .d({rnd, a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire [F-1:0] oa = o[1*F +: F];
  wire [F-1:0] ob = o[0*F +: F];
  wire [2:0] orn = o[W-1 -: 3];
  wire [F-1:0] zz; wire [7:0] ss;
  DW_fp_add #(sig_width, exp_width, ieee_compliance) u_core (.a(oa), .b(ob), .rnd(orn), .z(zz), .status(ss));
  assign z = arrive ? zz : {F{1'bx}};
  assign status = arrive ? ss : 8'bx;
endmodule

module DW_lp_piped_fp_div_ref #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter faithful_round = 0, parameter op_iso_mode = 0, parameter id_width = 8,
  parameter in_reg = 0, parameter stages = 4, parameter out_reg = 0, parameter no_pm = 1,
  parameter rst_mode = 0) (
  input clk, rst_n, input [sig_width+exp_width:0] a, input [sig_width+exp_width:0] b, input [2:0] rnd,
  output [sig_width+exp_width:0] z, output [7:0] status, `LP_HS_PORTS);
  localparam integer F = sig_width + exp_width + 1;
  localparam integer W = 2 * F + 3;
  wire [W-1:0] o; wire [31:0] cen;
  lp_piped_ref #(W, id_width, in_reg + stages - 1 + out_reg, rst_mode, no_pm) u (
    .clk(clk), .rst_n(rst_n), .d({rnd, a, b}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire [F-1:0] oa = o[1*F +: F];
  wire [F-1:0] ob = o[0*F +: F];
  wire [2:0] orn = o[W-1 -: 3];
  wire [F-1:0] zz; wire [7:0] ss;
  DW_fp_div #(sig_width, exp_width, ieee_compliance, faithful_round) u_core (
    .a(oa), .b(ob), .rnd(orn), .z(zz), .status(ss));
  assign z = arrive ? zz : {F{1'bx}};
  assign status = arrive ? ss : 8'bx;
endmodule

module DW_lp_piped_fp_sum3_ref #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter arch_type = 0, parameter op_iso_mode = 0, parameter id_width = 8,
  parameter in_reg = 0, parameter stages = 4, parameter out_reg = 0, parameter no_pm = 1,
  parameter rst_mode = 0) (
  input clk, rst_n, input [sig_width+exp_width:0] a, input [sig_width+exp_width:0] b, input [sig_width+exp_width:0] c, input [2:0] rnd,
  output [sig_width+exp_width:0] z, output [7:0] status, `LP_HS_PORTS);
  localparam integer F = sig_width + exp_width + 1;
  localparam integer W = 3 * F + 3;
  wire [W-1:0] o; wire [31:0] cen;
  lp_piped_ref #(W, id_width, in_reg + stages - 1 + out_reg, rst_mode, no_pm) u (
    .clk(clk), .rst_n(rst_n), .d({rnd, a, b, c}), .o(o), `LP_HS_CONN);
  assign pipe_census = cen;
  wire [F-1:0] oa = o[2*F +: F];
  wire [F-1:0] ob = o[1*F +: F];
  wire [F-1:0] oc = o[0*F +: F];
  wire [2:0] orn = o[W-1 -: 3];
  wire [F-1:0] zz; wire [7:0] ss;
  DW_fp_sum3 #(sig_width, exp_width, ieee_compliance, arch_type) u_core (
    .a(oa), .b(ob), .c(oc), .rnd(orn), .z(zz), .status(ss));
  assign z = arrive ? zz : {F{1'bx}};
  assign status = arrive ? ss : 8'bx;
endmodule
`undef LP_HS_PORTS
`undef LP_HS_CONN

// ---------------------------------------------------------------- counters
// DW_lp_cntr_up_df / _updn_df: integer count; the registered flag is the
// compare made at the previous edge (with that edge's term_val).
module lp_cntr_ref #(parameter width = 8, parameter rst_mode = 0, parameter reg_trmcnt = 0) (
  input clk, rst_n, enable, up_dn, ld_n, input [width-1:0] ld_count, term_val,
  output reg [width-1:0] count, output term_count_n);
  reg prev_hit;
  reg [width-1:0] n;
  always @* begin
    n = count;
    if (!ld_n) n = ld_count;
    else if (enable) n = up_dn ? count + 1 : count - 1;
  end
  task clr; begin count <= 0; prev_hit <= 0; end endtask
  task tick; begin count <= n; prev_hit <= (n == term_val); end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clr; else tick;
  end endgenerate
  assign term_count_n = reg_trmcnt ? !prev_hit : !(count == term_val);
endmodule

module DW_lp_cntr_up_df_ref #(parameter width = 8, parameter rst_mode = 0, parameter reg_trmcnt = 0) (
  input clk, rst_n, enable, ld_n, input [width-1:0] ld_count, term_val,
  output [width-1:0] count, output term_count_n);
  lp_cntr_ref #(width, rst_mode, reg_trmcnt) u (.clk(clk), .rst_n(rst_n), .enable(enable), .up_dn(1'b1),
    .ld_n(ld_n), .ld_count(ld_count), .term_val(term_val), .count(count), .term_count_n(term_count_n));
endmodule

module DW_lp_cntr_updn_df_ref #(parameter width = 8, parameter rst_mode = 0, parameter reg_trmcnt = 0) (
  input clk, rst_n, enable, up_dn, ld_n, input [width-1:0] ld_count, term_val,
  output [width-1:0] count, output term_count_n);
  lp_cntr_ref #(width, rst_mode, reg_trmcnt) u (.clk(clk), .rst_n(rst_n), .enable(enable), .up_dn(up_dn),
    .ld_n(ld_n), .ld_count(ld_count), .term_val(term_val), .count(count), .term_count_n(term_count_n));
endmodule

// -------------------------------------------------------------------- FIFO
// DW_lp_fifo_1c_df: a shift queue (q[0] is the head) with an integer
// count; the almost flags are re-evaluated only on a count change or
// level_change, from the next count and the ports at that edge.
module DW_lp_fifo_1c_df_ref #(parameter width = 8, parameter depth = 8,
                              parameter mem_mode = 3, parameter arch_type = 1,
                              parameter af_from_top = 1, parameter ram_re_ext = 0,
                              parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, init_n, input [$clog2(depth+1)-1:0] ae_level, af_level,
  input level_change, push_n, input [width-1:0] data_in, input pop_n,
  output [width-1:0] data_out, output [$clog2(depth+1)-1:0] word_cnt,
  output empty, output reg almost_empty, output half_full, output reg almost_full,
  output full, output reg error);
  reg [width-1:0] q [0:depth];
  integer n, nn, k;
  reg do_push, do_pop, bad;
  always @* begin
    do_pop  = !pop_n && n > 0;
    do_push = !push_n && (n < depth || !pop_n);
    bad     = (!push_n && n == depth && pop_n) || (!pop_n && n == 0);
    nn      = n + do_push - do_pop;
  end
  task clr; begin n = 0; almost_empty <= 1; almost_full <= 0; error <= 0; end endtask
  task tick;
    begin
      if (nn != n || level_change) begin
        almost_empty <= (nn <= ae_level);
        almost_full  <= af_from_top ? (nn >= depth - $signed({1'b0, af_level})) : (nn >= af_level);
      end
      error <= (err_mode == 2) ? bad : (error || bad);
      if (do_pop) for (k = 0; k < depth; k = k + 1) q[k] = q[k+1];
      if (do_push) q[n - do_pop] = data_in;
      n = nn;
    end
  endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else if (!init_n) clr; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n || !init_n) clr; else tick;
  end endgenerate
  assign data_out  = (n == 0) ? {width{1'bx}} : q[0];
  assign word_cnt  = n;
  assign empty     = (n == 0);
  assign full      = (n == depth);
  assign half_full = (n >= (depth + 1) / 2);
endmodule
