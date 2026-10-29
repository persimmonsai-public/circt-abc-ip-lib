// Reference models for the sequential and pipelined datapath blocks
// (doc/families/dp.md), compared cycle by cycle with the implementation by
// random simulation. Written differently from the RTL:
//   - the _seq models count cycles and compute the whole result with
//     Verilog operators when the count runs out (the RTL iterates);
//   - the _pipe and _stage models delay the *operands* and compute at the
//     output (the RTL computes first and delays the result).
// An output the library leaves undefined is driven X, which the testbench
// treats as a don't care.

// ------------------------------------------------------------ _seq models
// Handshake (library-defined, see DW_mult_seq.v): start wins over hold;
// an unheld operation completes num_cyc - 1 - early_start edges after the
// start edge; with input_mode = 0 the result is undefined if a/b move
// before completion (or, with output_mode = 0, while it is read); with
// output_mode = 0 the result outputs are undefined while complete = 0 and
// before the first completed operation; with output_mode = 1 they hold the
// last result (0 after reset).

module DW_mult_seq_ref #(parameter a_width = 3, parameter b_width = 3,
                         parameter tc_mode = 0, parameter num_cyc = 3,
                         parameter rst_mode = 0, parameter input_mode = 1,
                         parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b,
  output complete, output [a_width+b_width-1:0] product);
  localparam integer P = a_width + b_width;
  localparam integer L = num_cyc - 1 - early_start;
  integer left;
  reg [a_width-1:0] a0; reg [b_width-1:0] b0;
  reg bad, have;
  reg [P-1:0] res;
  wire moved = (input_mode == 0) && ((a != a0) || (b != b0));
  wire signed [P+1:0] sa = tc_mode ? $signed(a0) : $signed({1'b0, a0});
  wire signed [P+1:0] sb = tc_mode ? $signed(b0) : $signed({1'b0, b0});
  wire signed [P+1:0] full = sa * sb;
  task clear; begin left = 0; bad = 0; have = 0; res = 0; end endtask
  task tick;
    if (start) begin a0 = a; b0 = b; left = L; bad = 0; end
    else if (left > 0) begin
      if (moved) bad = 1;
      if (!hold) begin
        left = left - 1;
        if (left == 0) begin res = bad ? {P{1'bx}} : full[P-1:0]; have = 1; end
      end
    end
  endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else tick;
  end endgenerate
  assign complete = (left == 0);
  wire valid = (output_mode != 0) || (complete && have && !moved);
  assign product = valid ? res : {P{1'bx}};
endmodule

module DW_div_seq_ref #(parameter a_width = 3, parameter b_width = 3,
                        parameter tc_mode = 0, parameter num_cyc = 3,
                        parameter rst_mode = 0, parameter input_mode = 1,
                        parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b,
  output complete, output divide_by_0, output [a_width-1:0] quotient,
  output [b_width-1:0] remainder);
  localparam integer L = num_cyc - 1 - early_start;
  localparam integer RW = a_width + b_width + 1;
  integer left;
  reg [a_width-1:0] a0; reg [b_width-1:0] b0;
  reg bad, have;
  reg [RW-1:0] res;                       // {divide_by_0, quotient, remainder}
  wire moved = (input_mode == 0) && ((a != a0) || (b != b0));
  // 64-bit integer model; Verilog's signed / and % truncate toward zero
  reg signed [63:0] sa, sb, q, r;
  reg [a_width-1:0] eq; reg [b_width-1:0] er;
  always @* begin
    sa = tc_mode ? $signed(a0) : $signed({1'b0, a0});
    sb = tc_mode ? $signed(b0) : $signed({1'b0, b0});
    if (sb == 0) begin
      eq = tc_mode ? (sa < 0 ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}})
                   : {a_width{1'b1}};
      er = sa[b_width-1:0];
    end else begin
      q = sa / sb; r = sa % sb;
      eq = q[a_width-1:0]; er = r[b_width-1:0];
    end
  end
  task clear; begin left = 0; bad = 0; have = 0; res = 0; end endtask
  task tick;
    if (start) begin a0 = a; b0 = b; left = L; bad = 0; end
    else if (left > 0) begin
      if (moved) bad = 1;
      if (!hold) begin
        left = left - 1;
        if (left == 0) begin res = bad ? {RW{1'bx}} : {b0 == 0, eq, er}; have = 1; end
      end
    end
  endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else tick;
  end endgenerate
  assign complete = (left == 0);
  wire valid = (output_mode != 0) || (complete && have && !moved);
  wire [RW-1:0] o = valid ? res : {RW{1'bx}};
  assign {divide_by_0, quotient, remainder} = o;
endmodule

module DW_sqrt_seq_ref #(parameter width = 6, parameter tc_mode = 0,
                         parameter num_cyc = 3, parameter rst_mode = 0,
                         parameter input_mode = 1, parameter output_mode = 1,
                         parameter early_start = 0) (
  input clk, rst_n, hold, start, input [width-1:0] a,
  output complete, output [(width+1)/2-1:0] root);
  localparam integer R = (width + 1) / 2;
  localparam integer L = num_cyc - 1 - early_start;
  integer left;
  reg [width-1:0] a0;
  reg bad, have;
  reg [R-1:0] res;
  wire moved = (input_mode == 0) && (a != a0);
  // largest r with r*r <= |a0|, by counting up
  reg [width:0] mag; reg [R:0] rt;
  always @* begin
    mag = (tc_mode && a0[width-1]) ? (0 - {a0[width-1], a0}) : a0;
    rt = 0;
    while ((rt + 1) * (rt + 1) <= mag) rt = rt + 1;
  end
  task clear; begin left = 0; bad = 0; have = 0; res = 0; end endtask
  task tick;
    if (start) begin a0 = a; left = L; bad = 0; end
    else if (left > 0) begin
      if (moved) bad = 1;
      if (!hold) begin
        left = left - 1;
        if (left == 0) begin res = bad ? {R{1'bx}} : rt[R-1:0]; have = 1; end
      end
    end
  endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else tick;
  end endgenerate
  assign complete = (left == 0);
  wire valid = (output_mode != 0) || (complete && have && !moved);
  assign root = valid ? res : {R{1'bx}};
endmodule

// ----------------------------------------------------------- _pipe models
// dp_opnd_delay: the operands (plus a "cleared by reset" flag on top) go
// through L registers; the model computes from what comes out.
// stall_mode 0: advance every cycle; 1: only when en. rst_mode 0: none,
// 1: asynchronous, 2: synchronous; reset makes the output 0.

module dp_opnd_delay #(parameter W = 8, parameter L = 1, parameter stall_mode = 1,
                       parameter rst_mode = 1) (
  input clk, rst_n, en, input [W-1:0] d, output [W:0] q);
  reg [W:0] st [0:L];
  integer k;
  always @* st[0] = {1'b0, d};
  task adv; for (k = L; k >= 1; k = k - 1) st[k] <= st[k-1]; endtask
  task clr; for (k = 1; k <= L; k = k + 1) st[k] <= {1'b1, {W{1'b0}}}; endtask
  wire go = (stall_mode == 0) || en;
  generate
    if (L > 0 && rst_mode == 1) begin : g_a
      always @(posedge clk or negedge rst_n) if (!rst_n) clr; else if (go) adv;
    end else if (L > 0 && rst_mode == 2) begin : g_s
      always @(posedge clk) if (!rst_n) clr; else if (go) adv;
    end else if (L > 0) begin : g_n
      always @(posedge clk) if (go) adv;
    end
  endgenerate
  assign q = st[L];
endmodule

module DW_mult_pipe_ref #(parameter a_width = 2, parameter b_width = 2,
                          parameter num_stages = 2, parameter stall_mode = 1,
                          parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc, input [a_width-1:0] a, input [b_width-1:0] b,
  output [a_width+b_width-1:0] product);
  localparam integer P = a_width + b_width;
  wire [P+1:0] o;
  dp_opnd_delay #(P + 1, num_stages - 1, stall_mode, rst_mode) u_d (
    .clk(clk), .rst_n(rst_n), .en(en), .d({tc, a, b}), .q(o));
  wire [a_width-1:0] oa = o[P-1:b_width];
  wire [b_width-1:0] ob = o[b_width-1:0];
  wire signed [P+1:0] x = o[P] ? $signed(oa) : $signed({1'b0, oa});
  wire signed [P+1:0] y = o[P] ? $signed(ob) : $signed({1'b0, ob});
  wire signed [P+1:0] p = x * y;
  assign product = o[P+1] ? {P{1'b0}} : p[P-1:0];
endmodule

module DW_div_pipe_ref #(parameter a_width = 8, parameter b_width = 8,
                         parameter tc_mode = 0, parameter rem_mode = 1,
                         parameter num_stages = 2, parameter stall_mode = 1,
                         parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, input [a_width-1:0] a, input [b_width-1:0] b,
  output [a_width-1:0] quotient, output [b_width-1:0] remainder, output divide_by_0);
  localparam integer W = a_width + b_width;
  wire [W:0] o;
  dp_opnd_delay #(W, num_stages - 1, stall_mode, rst_mode) u_d (
    .clk(clk), .rst_n(rst_n), .en(en), .d({a, b}), .q(o));
  wire [a_width-1:0] oa = o[W-1:b_width];
  wire [b_width-1:0] ob = o[b_width-1:0];
  reg signed [63:0] sa, sb, q, r, m;
  reg [a_width-1:0] eq; reg [b_width-1:0] er;
  always @* begin
    sa = tc_mode ? $signed(oa) : $signed({1'b0, oa});
    sb = tc_mode ? $signed(ob) : $signed({1'b0, ob});
    if (sb == 0) begin
      eq = tc_mode ? (sa < 0 ? {1'b1, {(a_width-1){1'b0}}} : {1'b0, {(a_width-1){1'b1}}})
                   : {a_width{1'b1}};
      er = sa[b_width-1:0];
    end else begin
      q = sa / sb; r = sa % sb;
      m = (r != 0 && ((r < 0) != (sb < 0))) ? r + sb : r;
      eq = q[a_width-1:0];
      er = rem_mode ? r[b_width-1:0] : m[b_width-1:0];
    end
  end
  assign quotient    = o[W] ? {a_width{1'b0}} : eq;
  assign remainder   = o[W] ? {b_width{1'b0}} : er;
  assign divide_by_0 = o[W] ? 1'b0 : (ob == 0);
endmodule

module DW_sqrt_pipe_ref #(parameter width = 2, parameter tc_mode = 0,
                          parameter num_stages = 2, parameter stall_mode = 1,
                          parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, input [width-1:0] a, output [(width+1)/2-1:0] root);
  localparam integer R = (width + 1) / 2;
  wire [width:0] o;
  dp_opnd_delay #(width, num_stages - 1, stall_mode, rst_mode) u_d (
    .clk(clk), .rst_n(rst_n), .en(en), .d(a), .q(o));
  reg [width:0] mag; reg [R:0] rt;
  always @* begin
    mag = (tc_mode && o[width-1]) ? (0 - {o[width-1], o[width-1:0]}) : o[width-1:0];
    rt = 0;
    if (^mag !== 1'bx)
      while ((rt + 1) * (rt + 1) <= mag) rt = rt + 1;
    else rt = {(R+1){1'bx}};
  end
  assign root = o[width] ? {R{1'b0}} : rt[R-1:0];
endmodule

module DW_prod_sum_pipe_ref #(parameter a_width = 2, parameter b_width = 2,
                              parameter num_inputs = 2, parameter sum_width = 4,
                              parameter num_stages = 2, parameter stall_mode = 1,
                              parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc, input [a_width*num_inputs-1:0] a,
  input [b_width*num_inputs-1:0] b, output [sum_width-1:0] sum);
  localparam integer AW = a_width * num_inputs;
  localparam integer BW = b_width * num_inputs;
  localparam integer W  = AW + BW + 1;
  localparam integer XW = a_width + b_width + num_inputs + sum_width;
  wire [W:0] o;
  dp_opnd_delay #(W, num_stages - 1, stall_mode, rst_mode) u_d (
    .clk(clk), .rst_n(rst_n), .en(en), .d({tc, a, b}), .q(o));
  wire          otc = o[W-1];
  wire [AW-1:0] oa  = o[AW+BW-1:BW];
  wire [BW-1:0] ob  = o[BW-1:0];
  reg signed [XW-1:0] x, y, e;
  reg [a_width-1:0] ai; reg [b_width-1:0] bi;
  integer i;
  always @* begin
    e = 0;
    for (i = 0; i < num_inputs; i = i + 1) begin
      ai = oa >> (i * a_width); bi = ob >> (i * b_width);
      x = otc ? $signed(ai) : $signed({1'b0, ai});
      y = otc ? $signed(bi) : $signed({1'b0, bi});
      e = e + x * y;
    end
  end
  assign sum = o[W] ? {sum_width{1'b0}} : e[sum_width-1:0];
endmodule

// ---------------------------------------------------------- _stage models
// No reset and no enable: the operands are delayed by stages - 1 clocks.

module dp_mult_stages_ref #(parameter A_width = 8, parameter B_width = 8,
                            parameter stages = 2) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  localparam integer P = A_width + B_width;
  wire [P+1:0] o;
  dp_opnd_delay #(P + 1, stages - 1, 0, 0) u_d (
    .clk(CLK), .rst_n(1'b1), .en(1'b1), .d({TC, A, B}), .q(o));
  wire [A_width-1:0] oa = o[P-1:B_width];
  wire [B_width-1:0] ob = o[B_width-1:0];
  wire signed [P+1:0] x = o[P] ? $signed(oa) : $signed({1'b0, oa});
  wire signed [P+1:0] y = o[P] ? $signed(ob) : $signed({1'b0, ob});
  wire signed [P+1:0] p = x * y;
  assign PRODUCT = p[P-1:0];
endmodule

module DW02_mult_2_stage_ref #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  dp_mult_stages_ref #(A_width, B_width, 2) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule

module DW02_mult_3_stage_ref #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  dp_mult_stages_ref #(A_width, B_width, 3) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule

module DW02_mult_4_stage_ref #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  dp_mult_stages_ref #(A_width, B_width, 4) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule

module DW02_mult_5_stage_ref #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  dp_mult_stages_ref #(A_width, B_width, 5) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule

module DW02_mult_6_stage_ref #(parameter A_width = 8, parameter B_width = 8) (
  input [A_width-1:0] A, input [B_width-1:0] B, input TC, CLK,
  output [A_width+B_width-1:0] PRODUCT);
  dp_mult_stages_ref #(A_width, B_width, 6) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(PRODUCT));
endmodule

module CW_mult_n_stage_ref #(parameter wA = 8, parameter wB = 8, parameter stages = 2) (
  input [wA-1:0] A, input [wB-1:0] B, input TC, CLK, output [wA+wB-1:0] Z);
  dp_mult_stages_ref #(wA, wB, stages) u (.A(A), .B(B), .TC(TC), .CLK(CLK), .PRODUCT(Z));
endmodule

// ------------------------------------------------------- pipeline registers
// DW_pl_reg: N = in_reg + stages - 1 + out_reg stages; enable[i] loads
// stage i from stage i - 1 (stage 0 from data_in). Written as an array
// updated last stage first, unlike the RTL's packed vector.
module DW_pl_reg_ref #(parameter width = 8, parameter in_reg = 0, parameter stages = 4,
                       parameter out_reg = 0, parameter rst_mode = 0) (
  input clk, rst_n, input [stages-2+in_reg+out_reg:0] enable,
  input [width-1:0] data_in, output [width-1:0] data_out);
  localparam integer N = stages - 1 + in_reg + out_reg;
  reg [width-1:0] st [0:N];
  integer k;
  always @* st[0] = data_in;
  task adv; for (k = N; k >= 1; k = k - 1) if (enable[k-1]) st[k] <= st[k-1]; endtask
  task clr; for (k = 1; k <= N; k = k + 1) st[k] <= {width{1'b0}}; endtask
  generate
    if (N > 0 && rst_mode == 0) begin : g_a
      always @(posedge clk or negedge rst_n) if (!rst_n) clr; else adv;
    end else if (N > 0) begin : g_s
      always @(posedge clk) if (!rst_n) clr; else adv;
    end
  endgenerate
  assign data_out = st[N];
endmodule

// DW04_shad_reg: system register on sys_clk; shadow register on shad_clk
// that captures sys_out (SE = 0) or shifts SI in at bit 0 (SE = 1), SO its
// MSB. bld_shad_reg = 0: shad_out = SO = 0. Async active-low reset.
module DW04_shad_reg_ref #(parameter width = 8, parameter bld_shad_reg = 1) (
  input [width-1:0] datain, input sys_clk, shad_clk, reset, SI, SE,
  output reg [width-1:0] sys_out, output [width-1:0] shad_out, output SO);
  reg [width-1:0] sh;
  integer k;
  always @(posedge sys_clk or negedge reset)
    if (!reset) sys_out <= 0; else sys_out <= datain;
  always @(posedge shad_clk or negedge reset)
    if (!reset) sh <= 0;
    else if (!SE) sh <= sys_out;
    else begin
      for (k = width - 1; k > 0; k = k - 1) sh[k] <= sh[k-1];
      sh[0] <= SI;
    end
  assign shad_out = bld_shad_reg ? sh : {width{1'b0}};
  assign SO = bld_shad_reg ? sh[width-1] : 1'b0;
endmodule

// ------------------------------------------------ ChipWare-only _seq models
// CW_add_seq / CW_sub_seq: same handshake as DW_mult_seq_ref; the result
// is a +/- b with Verilog operators, mod 2^a_width.
module dp_addsub_seq_ref #(parameter a_width = 3, parameter b_width = 3,
                           parameter num_cyc = 3, parameter rst_mode = 0,
                           parameter input_mode = 1, parameter output_mode = 1,
                           parameter early_start = 0, parameter sub = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b,
  output complete, output [a_width-1:0] res);
  localparam integer L = num_cyc - 1 - early_start;
  integer left;
  reg [a_width-1:0] a0; reg [b_width-1:0] b0;
  reg bad, have;
  reg [a_width-1:0] r;
  wire moved = (input_mode == 0) && ((a != a0) || (b != b0));
  wire [a_width+b_width:0] full = sub ? a0 - b0 : a0 + b0;
  task clear; begin left = 0; bad = 0; have = 0; r = 0; end endtask
  task tick;
    if (start) begin a0 = a; b0 = b; left = L; bad = 0; end
    else if (left > 0) begin
      if (moved) bad = 1;
      if (!hold) begin
        left = left - 1;
        if (left == 0) begin r = bad ? {a_width{1'bx}} : full[a_width-1:0]; have = 1; end
      end
    end
  endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else tick;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else tick;
  end endgenerate
  assign complete = (left == 0);
  wire valid = (output_mode != 0) || (complete && have && !moved);
  assign res = valid ? r : {a_width{1'bx}};
endmodule

module CW_add_seq_ref #(parameter a_width = 3, parameter b_width = 3, parameter num_cyc = 3,
                        parameter rst_mode = 0, parameter input_mode = 1,
                        parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b,
  output complete, output [a_width-1:0] sum);
  dp_addsub_seq_ref #(a_width, b_width, num_cyc, rst_mode, input_mode, output_mode, early_start, 0) u (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b), .complete(complete), .res(sum));
endmodule

module CW_sub_seq_ref #(parameter a_width = 3, parameter b_width = 3, parameter num_cyc = 3,
                        parameter rst_mode = 0, parameter input_mode = 1,
                        parameter output_mode = 1, parameter early_start = 0) (
  input clk, rst_n, hold, start, input [a_width-1:0] a, input [b_width-1:0] b,
  output complete, output [a_width-1:0] diff);
  dp_addsub_seq_ref #(a_width, b_width, num_cyc, rst_mode, input_mode, output_mode, early_start, 1) u (
    .clk(clk), .rst_n(rst_n), .hold(hold), .start(start), .a(a), .b(b), .complete(complete), .res(diff));
endmodule
