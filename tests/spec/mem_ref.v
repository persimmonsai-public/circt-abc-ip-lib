// Reference models for the memory / FIFO / stack / clock-domain-crossing
// family (tests/manifest.d/mem.yaml), compared cycle by cycle with the
// implementation by flow/hooks/mem.py. Written for clarity, not area, and
// deliberately unlike the implementations:
//   RAMs        per-word loops instead of indexed writes;
//   FIFOs       a head index plus a word count (single clock), or unbounded
//               integer push/pop totals carried through delay lines (dual
//               clock) -- no wrapped pointers and no Gray code;
//   stacks      an array indexed by the word count;
//   CDC blocks  event counts and binary values through delay lines; the
//               handshakes as explicit state machines.
// Simulation only (tasks, integers, `%`); never synthesized.

// ---------------------------------------------------------------- RAMs ----

module DW_ram_rw_s_dff_ref #(parameter data_width = 8, parameter depth = 8,
                             parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rw_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_out);
  reg [data_width-1:0] mem [0:depth-1];
  integer i;
  task wr; for (i = 0; i < depth; i = i + 1) if (!cs_n && !wr_n && rw_addr == i) mem[i] <= data_in; endtask
  task clr; for (i = 0; i < depth; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clr; else wr;
  end endgenerate
  reg [data_width-1:0] rd;
  always @* begin rd = 0; for (i = 0; i < depth; i = i + 1) if (rw_addr == i) rd = mem[i]; end
  assign data_out = rd;
endmodule

module DW_ram_2r_w_s_dff_ref #(parameter data_width = 8, parameter depth = 8,
                               parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_rd1_out, data_rd2_out);
  reg [data_width-1:0] mem [0:depth-1];
  integer i;
  task wr; for (i = 0; i < depth; i = i + 1) if (!cs_n && !wr_n && wr_addr == i) mem[i] <= data_in; endtask
  task clr; for (i = 0; i < depth; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clr; else wr;
  end endgenerate
  reg [data_width-1:0] r1, r2;
  always @* begin
    r1 = 0; r2 = 0;
    for (i = 0; i < depth; i = i + 1) begin
      if (rd1_addr == i) r1 = mem[i];
      if (rd2_addr == i) r2 = mem[i];
    end
  end
  assign data_rd1_out = r1;
  assign data_rd2_out = r2;
endmodule

// Two write ports, two read ports, 2^addr_width words; port 1 wins a
// same-address write; a disabled read port reads 0.
module DW_ram_2r_2w_s_dff_ref #(parameter width = 8, parameter addr_width = 3,
                                parameter rst_mode = 0) (
  input clk, rst_n, en_w1_n, input [addr_width-1:0] addr_w1, input [width-1:0] data_w1,
  input en_w2_n, input [addr_width-1:0] addr_w2, input [width-1:0] data_w2,
  input en_r1_n, input [addr_width-1:0] addr_r1, output reg [width-1:0] data_r1,
  input en_r2_n, input [addr_width-1:0] addr_r2, output reg [width-1:0] data_r2);
  localparam integer D = 1 << addr_width;
  reg [width-1:0] mem [0:D-1];
  integer i;
  task wr; for (i = 0; i < D; i = i + 1)
    if (!en_w1_n && addr_w1 == i) mem[i] <= data_w1;
    else if (!en_w2_n && addr_w2 == i) mem[i] <= data_w2;
  endtask
  task clr; for (i = 0; i < D; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clr; else wr;
  end endgenerate
  always @* begin
    data_r1 = 0; data_r2 = 0;
    for (i = 0; i < D; i = i + 1) begin
      if (!en_r1_n && addr_r1 == i) data_r1 = mem[i];
      if (!en_r2_n && addr_r2 == i) data_r2 = mem[i];
    end
  end
endmodule

// Strobed-write RAMs: the write clock is the rising edge of wr_n, or of
// test_clk in test_mode.
module DW_ram_r_w_a_dff_ref #(parameter data_width = 8, parameter depth = 8,
                              parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr, wr_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_out);
  reg [data_width-1:0] mem [0:depth-1];
  wire wclk = (test_mode & test_clk) | (~test_mode & wr_n);
  integer i;
  task wr; for (i = 0; i < depth; i = i + 1)
    if (cs_n == 1'b0 && (test_mode == 1'b0 || wr_n == 1'b0) && wr_addr == i) mem[i] <= data_in; endtask
  task clr; for (i = 0; i < depth; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge wclk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge wclk) if (!rst_n) clr; else wr;
  end endgenerate
  reg [data_width-1:0] rd;
  always @* begin rd = 0; for (i = 0; i < depth; i = i + 1) if (rd_addr == i) rd = mem[i]; end
  assign data_out = rd;
endmodule

module DW_ram_rw_a_dff_ref #(parameter data_width = 8, parameter depth = 8,
                             parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rw_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_out);
  reg [data_width-1:0] mem [0:depth-1];
  wire wclk = (test_mode & test_clk) | (~test_mode & wr_n);
  integer i;
  task wr; for (i = 0; i < depth; i = i + 1)
    if (cs_n == 1'b0 && (test_mode == 1'b0 || wr_n == 1'b0) && rw_addr == i) mem[i] <= data_in; endtask
  task clr; for (i = 0; i < depth; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge wclk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge wclk) if (!rst_n) clr; else wr;
  end endgenerate
  reg [data_width-1:0] rd;
  always @* begin rd = 0; for (i = 0; i < depth; i = i + 1) if (rw_addr == i) rd = mem[i]; end
  assign data_out = rd;
endmodule

module DW_ram_2r_w_a_dff_ref #(parameter data_width = 8, parameter depth = 8,
                               parameter rst_mode = 0) (
  input rst_n, cs_n, wr_n, test_mode, test_clk,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_rd1_out, data_rd2_out);
  reg [data_width-1:0] mem [0:depth-1];
  wire wclk = (test_mode & test_clk) | (~test_mode & wr_n);
  integer i;
  task wr; for (i = 0; i < depth; i = i + 1)
    if (cs_n == 1'b0 && (test_mode == 1'b0 || wr_n == 1'b0) && wr_addr == i) mem[i] <= data_in; endtask
  task clr; for (i = 0; i < depth; i = i + 1) mem[i] <= 0; endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge wclk or negedge rst_n) if (!rst_n) clr; else wr;
  end else begin : g_s
    always @(posedge wclk) if (!rst_n) clr; else wr;
  end endgenerate
  reg [data_width-1:0] r1, r2;
  always @* begin
    r1 = 0; r2 = 0;
    for (i = 0; i < depth; i = i + 1) begin
      if (rd1_addr == i) r1 = mem[i];
      if (rd2_addr == i) r2 = mem[i];
    end
  end
  assign data_rd1_out = r1;
  assign data_rd2_out = r2;
endmodule

// ------------------------------------------------- single-clock FIFOs ----

// Controller model: head index + word count; the write address is derived.
module DW_fifoctl_s1_sf_ref #(parameter depth = 4, parameter ae_level = 1,
                              parameter af_level = 1, parameter err_mode = 0,
                              parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  output we_n, empty, almost_empty, half_full, almost_full, full, error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr);
  integer head, n;
  reg err;
  wire do_pop  = !pop_req_n && n > 0;
  wire do_push = !push_req_n && (n < depth || do_pop);
  wire bad     = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0);
  task step; begin
    if (do_pop) head <= (head + 1) % depth;
    n <= n + do_push - do_pop;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin head <= 0; n <= 0; err <= 0; end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign we_n = !do_push;
  assign rd_addr = head;
  assign wr_addr = (head + n) % depth;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);          // n >= ceil(depth/2)
  assign almost_full = (n + af_level >= depth);
  assign full = (n == depth);
  assign error = err;
endmodule

module DW_fifoctl_s1_df_ref #(parameter depth = 4, parameter err_mode = 0,
                              parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  output we_n, empty, almost_empty, half_full, almost_full, full, error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr);
  integer head, n;
  reg err;
  wire do_pop  = !pop_req_n && n > 0;
  wire do_push = !push_req_n && (n < depth || do_pop);
  wire bad     = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0);
  task step; begin
    if (do_pop) head <= (head + 1) % depth;
    n <= n + do_push - do_pop;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin head <= 0; n <= 0; err <= 0; end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign we_n = !do_push;
  assign rd_addr = head;
  assign wr_addr = (head + n) % depth;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);
  assign almost_full = (n >= af_thresh);
  assign full = (n == depth);
  assign error = err;
endmodule

// Queue model: q[0] is the head; a pop shifts everything down one place.
module DW_fifo_s1_df_ref #(parameter width = 8, parameter depth = 4,
                           parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input [width-1:0] data_in,
  output empty, almost_empty, half_full, almost_full, full, error,
  output [width-1:0] data_out);
  reg [width-1:0] q [0:depth-1];
  integer n, i;
  reg err, do_push, do_pop, bad;
  task step; begin
    do_pop  = !pop_req_n && n > 0;
    do_push = !push_req_n && (n < depth || do_pop);
    bad     = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0);
    if (do_pop) for (i = 0; i < depth - 1; i = i + 1) q[i] <= q[i+1];
    if (do_push) q[do_pop ? n - 1 : n] <= data_in;
    n <= n + do_push - do_pop;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin
    n <= 0; err <= 0;
    if (rst_mode < 2) for (i = 0; i < depth; i = i + 1) q[i] <= 0;
  end endtask
  generate if (rst_mode == 0 || rst_mode == 2) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign data_out     = q[0];
  assign empty        = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full    = (2 * n >= depth);
  assign almost_full  = (n >= af_thresh);
  assign full         = (n == depth);
  assign error        = err;
endmodule

// ----------------------------------------------- asymmetric data buffers ----
// The staged subwords as a list (sw[0] first); a word is assembled only
// when it is pushed, by placing list entries at their byte_order positions.
module DW_asymdata_inbuf_ref #(parameter in_width = 8, parameter out_width = 16,
                               parameter err_mode = 0, parameter byte_order = 0,
                               parameter flush_value = 0) (
  input clk_push, rst_push_n, init_push_n, push_req_n, input [in_width-1:0] data_in,
  input flush_n, fifo_full, output push_wd_n, output reg [out_width-1:0] data_out,
  output inbuf_full, output part_wd, output reg push_error);
  localparam integer K = out_width / in_width;
  reg [in_width-1:0] sw [0:K-1];
  integer n, i, p;
  wire flush = !flush_n && n > 0;
  wire word  = flush || (!push_req_n && n == K - 1);
  always @* begin
    data_out = {out_width{1'bx}};
    if (word) begin
      for (i = 0; i < K; i = i + 1) begin
        p = byte_order ? i : K - 1 - i;
        if (i < n) data_out[p*in_width +: in_width] = sw[i];
        else if (!flush && i == n) data_out[p*in_width +: in_width] = data_in;
        else data_out[p*in_width +: in_width] = {in_width{flush_value != 0}};
      end
    end
  end
  task clr; begin n = 0; push_error <= 0; end endtask
  task tick; begin
    if (word && fifo_full) push_error <= 1;
    if (flush) begin
      n = 0;
      if (!push_req_n) begin sw[0] = data_in; n = 1; end
    end else if (!push_req_n) begin
      if (n == K - 1) n = 0; else begin sw[n] = data_in; n = n + 1; end
    end
  end endtask
  always @(posedge clk_push or negedge rst_push_n)
    if (!rst_push_n) clr; else if (!init_push_n) clr; else tick;
  assign push_wd_n  = !word;
  assign inbuf_full = (K > 1) && (n == K - 1);
  assign part_wd    = (n > 0);
endmodule

// The current word's popped-subword count; the subword is picked from
// data_in by its byte_order position.
module DW_asymdata_outbuf_ref #(parameter in_width = 16, parameter out_width = 8,
                                parameter err_mode = 0, parameter byte_order = 0) (
  input clk_pop, rst_pop_n, init_pop_n, pop_req_n, input [in_width-1:0] data_in,
  input fifo_empty, output pop_wd_n, output [out_width-1:0] data_out,
  output part_wd, output reg pop_error);
  localparam integer K = in_width / out_width;
  integer n;
  wire [31:0] pos = byte_order ? n : K - 1 - n;
  assign data_out = data_in[pos*out_width +: out_width];
  assign pop_wd_n = !(!pop_req_n && !fifo_empty && n == K - 1);
  assign part_wd  = (n > 0);
  task clr; begin n = 0; pop_error <= 0; end endtask
  task tick; begin
    if (!pop_req_n && fifo_empty) pop_error <= 1;
    if (!pop_req_n && !fifo_empty) n = (n == K - 1) ? 0 : n + 1;
  end endtask
  always @(posedge clk_pop or negedge rst_pop_n)
    if (!rst_pop_n) clr; else if (!init_pop_n) clr; else tick;
endmodule

// --------------------------------------------------------------- stacks ----

module DW_stackctl_ref #(parameter depth = 8, parameter err_mode = 0,
                         parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n,
  output we_n, empty, full, error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr);
  integer n;
  reg err;
  wire do_push = !push_req_n && n < depth;
  wire do_pop  = !pop_req_n && push_req_n && n > 0;
  wire bad     = (!push_req_n && n == depth) || (!pop_req_n && push_req_n && n == 0);
  task step; begin
    n <= n + do_push - do_pop;
    err <= (err_mode == 1) ? bad : (err | bad);
  end endtask
  task clear; begin n <= 0; err <= 0; end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign we_n = !do_push;
  assign wr_addr = (n < depth) ? n : depth - 1;
  assign rd_addr = (n > 0) ? n - 1 : 0;
  assign empty = (n == 0);
  assign full = (n == depth);
  assign error = err;
endmodule

module DW_stack_ref #(parameter width = 8, parameter depth = 8,
                      parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, input [width-1:0] data_in,
  output empty, full, error, output [width-1:0] data_out);
  reg [width-1:0] s [0:depth-1];
  integer n, i;
  reg err, do_push, do_pop, bad;
  task step; begin
    do_push = !push_req_n && n < depth;
    do_pop  = !pop_req_n && push_req_n && n > 0;
    bad     = (!push_req_n && n == depth) || (!pop_req_n && push_req_n && n == 0);
    if (do_push) s[n] <= data_in;
    n <= n + do_push - do_pop;
    err <= (err_mode == 1) ? bad : (err | bad);
  end endtask
  task clear; begin
    n <= 0; err <= 0;
    if (rst_mode < 2) for (i = 0; i < depth; i = i + 1) s[i] <= 0;
  end endtask
  generate if (rst_mode == 0 || rst_mode == 2) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign data_out = (n > 0) ? s[n-1] : s[0];
  assign empty = (n == 0);
  assign full = (n == depth);
  assign error = err;
endmodule

// --------------------------------------------------- dual-clock FIFOs ----

// Push and pop totals as plain integers; each domain sees the other's total
// through a delay line of push_sync / pop_sync flops on its own clock.
module DW_fifoctl_s2_sf_ref #(parameter depth = 8, parameter push_ae_lvl = 2,
                              parameter push_af_lvl = 2, parameter pop_ae_lvl = 2,
                              parameter pop_af_lvl = 2, parameter err_mode = 0,
                              parameter push_sync = 2, parameter pop_sync = 2,
                              parameter rst_mode = 0, parameter tst_mode = 0) (
  input clk_push, clk_pop, rst_n, push_req_n, pop_req_n,
  output we_n, push_empty, push_ae, push_hf, push_af, push_full, push_error,
  output pop_empty, pop_ae, pop_hf, pop_af, pop_full, pop_error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr,
  output [$clog2(depth + 1)-1:0] push_word_count, pop_word_count,
  input test);
  integer pushed, popped, i;
  integer seen_popped [0:3];                 // in clk_push
  integer seen_pushed [0:3];                 // in clk_pop
  reg perr, rerr;
  wire signed [31:0] n_s = pushed - seen_popped[push_sync - 1];
  wire signed [31:0] n_d = seen_pushed[pop_sync - 1] - popped;
  wire do_push = !push_req_n && n_s < depth;
  wire do_pop  = !pop_req_n && n_d > 0;
  task s_step; begin
    pushed <= pushed + do_push;
    seen_popped[0] <= popped;
    for (i = 1; i < 4; i = i + 1) seen_popped[i] <= seen_popped[i-1];
    perr <= (!push_req_n && n_s == depth) || (err_mode == 0 && perr);
  end endtask
  task s_clear; begin
    pushed <= 0; perr <= 0;
    for (i = 0; i < 4; i = i + 1) seen_popped[i] <= 0;
  end endtask
  task d_step; begin
    popped <= popped + do_pop;
    seen_pushed[0] <= pushed;
    for (i = 1; i < 4; i = i + 1) seen_pushed[i] <= seen_pushed[i-1];
    rerr <= (!pop_req_n && n_d == 0) || (err_mode == 0 && rerr);
  end endtask
  task d_clear; begin
    popped <= 0; rerr <= 0;
    for (i = 0; i < 4; i = i + 1) seen_pushed[i] <= 0;
  end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk_push or negedge rst_n) if (!rst_n) s_clear; else s_step;
    always @(posedge clk_pop  or negedge rst_n) if (!rst_n) d_clear; else d_step;
  end else begin : g_s
    always @(posedge clk_push) if (!rst_n) s_clear; else s_step;
    always @(posedge clk_pop)  if (!rst_n) d_clear; else d_step;
  end endgenerate
  assign we_n = !do_push;
  assign wr_addr = pushed % depth;
  assign rd_addr = popped % depth;
  assign push_word_count = n_s;
  assign pop_word_count = n_d;
  assign push_empty = (n_s == 0);
  assign push_ae = (n_s <= push_ae_lvl);
  assign push_hf = (2 * n_s >= depth);
  assign push_af = (n_s + push_af_lvl >= depth);
  assign push_full = (n_s == depth);
  assign push_error = perr;
  assign pop_empty = (n_d == 0);
  assign pop_ae = (n_d <= pop_ae_lvl);
  assign pop_hf = (2 * n_d >= depth);
  assign pop_af = (n_d + pop_af_lvl >= depth);
  assign pop_full = (n_d == depth);
  assign pop_error = rerr;
endmodule

module DW_fifo_s2_sf_ref #(parameter width = 8, parameter depth = 8,
                           parameter push_ae_lvl = 2, parameter push_af_lvl = 2,
                           parameter pop_ae_lvl = 2, parameter pop_af_lvl = 2,
                           parameter err_mode = 0, parameter push_sync = 2,
                           parameter pop_sync = 2, parameter rst_mode = 0) (
  input clk_push, clk_pop, rst_n, push_req_n, pop_req_n, input [width-1:0] data_in,
  output push_empty, push_ae, push_hf, push_af, push_full, push_error,
  output pop_empty, pop_ae, pop_hf, pop_af, pop_full, pop_error,
  output [width-1:0] data_out);
  reg [width-1:0] slot [0:depth-1];         // word k lives in slot k % depth
  integer pushed, popped, i;
  integer seen_popped [0:3];
  integer seen_pushed [0:3];
  reg perr, rerr;
  wire signed [31:0] n_s = pushed - seen_popped[push_sync - 1];
  wire signed [31:0] n_d = seen_pushed[pop_sync - 1] - popped;
  wire do_push = !push_req_n && n_s < depth;
  wire do_pop  = !pop_req_n && n_d > 0;
  task s_step; begin
    if (do_push) slot[pushed % depth] <= data_in;
    pushed <= pushed + do_push;
    seen_popped[0] <= popped;
    for (i = 1; i < 4; i = i + 1) seen_popped[i] <= seen_popped[i-1];
    perr <= (!push_req_n && n_s == depth) || (err_mode == 0 && perr);
  end endtask
  task s_clear; begin
    pushed <= 0; perr <= 0;
    for (i = 0; i < 4; i = i + 1) seen_popped[i] <= 0;
    if (rst_mode < 2) for (i = 0; i < depth; i = i + 1) slot[i] <= 0;
  end endtask
  task d_step; begin
    popped <= popped + do_pop;
    seen_pushed[0] <= pushed;
    for (i = 1; i < 4; i = i + 1) seen_pushed[i] <= seen_pushed[i-1];
    rerr <= (!pop_req_n && n_d == 0) || (err_mode == 0 && rerr);
  end endtask
  task d_clear; begin
    popped <= 0; rerr <= 0;
    for (i = 0; i < 4; i = i + 1) seen_pushed[i] <= 0;
  end endtask
  generate if (rst_mode == 0 || rst_mode == 2) begin : g_a
    always @(posedge clk_push or negedge rst_n) if (!rst_n) s_clear; else s_step;
    always @(posedge clk_pop  or negedge rst_n) if (!rst_n) d_clear; else d_step;
  end else begin : g_s
    always @(posedge clk_push) if (!rst_n) s_clear; else s_step;
    always @(posedge clk_pop)  if (!rst_n) d_clear; else d_step;
  end endgenerate
  assign data_out = slot[popped % depth];
  assign push_empty = (n_s == 0);
  assign push_ae = (n_s <= push_ae_lvl);
  assign push_hf = (2 * n_s >= depth);
  assign push_af = (n_s + push_af_lvl >= depth);
  assign push_full = (n_s == depth);
  assign push_error = perr;
  assign pop_empty = (n_d == 0);
  assign pop_ae = (n_d <= pop_ae_lvl);
  assign pop_hf = (2 * n_d >= depth);
  assign pop_af = (n_d + pop_af_lvl >= depth);
  assign pop_full = (n_d == depth);
  assign pop_error = rerr;
endmodule

// -------------------------------------------------------- CDC blocks ----

// Synchronizer model: an explicit list of stages. Also used by the other
// CDC reference models as their delay line.
module DW_sync_ref #(parameter width = 8, parameter f_sync_type = 2,
                     parameter tst_mode = 0, parameter verif_en = 1) (
  input clk_d, rst_d_n, init_d_n, input [width-1:0] data_s, input test,
  output [width-1:0] data_d);
  reg [width-1:0] scan, neg1;
  reg [width-1:0] st [0:3];
  integer i, ft, np;
  initial begin
    ft = f_sync_type % 8;
    np = (ft == 1) ? 1 : (ft > 4) ? 4 : ft;
  end
  wire [width-1:0] din = (tst_mode == 1 && test === 1'b1) ? scan : data_s;
  always @(negedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin scan <= 0; neg1 <= 0; end
    else begin scan <= data_s; neg1 <= din; end
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) for (i = 0; i < 4; i = i + 1) st[i] <= 0;
    else begin
      st[0] <= (ft == 1) ? neg1 : din;
      for (i = 1; i < 4; i = i + 1) st[i] <= st[i-1];
    end
  assign data_d = (ft == 0) ? din : st[np - 1];
endmodule

// Filtered bus synchronizer: edge timestamps of the transition's first and
// last change; it closes once the bus has held for filt_d edges.
module DW_data_sync_1c_ref #(parameter width = 8, parameter f_sync_type = 2,
                             parameter filt_size = 1, parameter tst_mode = 0,
                             parameter verif_en = 1) (
  input clk_d, rst_d_n, init_d_n, input [width-1:0] data_s, input [filt_size-1:0] filt_d,
  input test, output reg data_avail_d, output reg [width-1:0] data_d,
  output reg [filt_size:0] max_skew_d);
  wire [width-1:0] s;
  DW_sync_ref #(width, f_sync_type, tst_mode, verif_en) u_s (clk_d, rst_d_n, init_d_n, data_s, test, s);
  reg [width-1:0] prev;
  integer t, first, lastc, open, sk;
  task clr; begin
    prev = 0; data_d <= 0; data_avail_d <= 0; max_skew_d <= 0; t = 0; open = 0; lastc = 0; first = 0;
  end endtask
  task tick; begin
    t = t + 1;
    data_avail_d <= 0;
    if (s != prev) begin
      if (!open) first = t;
      lastc = t; open = 1;
    end
    prev = s;
    if (open && t - lastc >= filt_d) begin
      open = 0;
      if (s != data_d) begin
        sk = lastc - first;
        data_d <= s; data_avail_d <= 1;
        max_skew_d <= (sk > (1 << (filt_size + 1)) - 1) ? (1 << (filt_size + 1)) - 1 : sk;
      end
    end
  end endtask
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n) clr; else if (!init_d_n) clr; else tick;
endmodule

// Quasi-synchronous transfer: the send count's parity, read directly by
// clk_d (no synchronizer); each parity change seen is one delivery.
module qsync_ref #(parameter width = 8, parameter reg_s = 1, parameter reg_d = 1) (
  input clk_s, rst_s_n, init_s_n, send_s, input [width-1:0] data_s,
  input clk_d, rst_d_n, init_d_n, output reg data_avail_d, output [width-1:0] data_d);
  integer sent, got;
  reg [width-1:0] hold, dq;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin sent <= 0; hold <= 0; end
    else if (send_s) begin sent <= sent + 1; hold <= data_s; end
  wire [width-1:0] src = reg_s ? hold : data_s;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin got <= 0; data_avail_d <= 0; dq <= 0; end
    else begin
      data_avail_d <= (sent % 2) != (got % 2);
      if ((sent % 2) != (got % 2)) dq <= src;
      got <= sent;
    end
  assign data_d = reg_d ? dq : src;
endmodule

module DW_data_qsync_hl_ref #(parameter width = 8, parameter clk_ratio = 2, parameter tst_mode = 0) (
  input clk_s, rst_s_n, init_s_n, send_s, input [width-1:0] data_s,
  input clk_d, rst_d_n, init_d_n, output data_avail_d, output [width-1:0] data_d, input test);
  qsync_ref #(width, 1, 1) u (clk_s, rst_s_n, init_s_n, send_s, data_s, clk_d, rst_d_n, init_d_n,
                              data_avail_d, data_d);
endmodule

module DW_data_qsync_lh_ref #(parameter width = 8, parameter clk_ratio = 2, parameter reg_data_s = 1,
                              parameter reg_data_d = 1, parameter tst_mode = 0) (
  input clk_s, rst_s_n, init_s_n, send_s, input [width-1:0] data_s,
  input clk_d, rst_d_n, init_d_n, output data_avail_d, output [width-1:0] data_d, input test);
  qsync_ref #(width, reg_data_s, reg_data_d) u (clk_s, rst_s_n, init_s_n, send_s, data_s, clk_d,
                                                rst_d_n, init_d_n, data_avail_d, data_d);
endmodule

// Event count in clk_s; its parity, synchronized, shows each event once.
module DW_pulse_sync_ref #(parameter reg_event = 1, parameter f_sync_type = 2,
                           parameter tst_mode = 0, parameter verif_en = 1,
                           parameter pulse_mode = 0) (
  input clk_s, rst_s_n, init_s_n, event_s, clk_d, rst_d_n, init_d_n, test,
  output event_d);
  integer events;
  reg prev, seen, outq;
  reg hit;
  always @* case (pulse_mode)
    0: hit = event_s;
    1: hit = event_s && !prev;
    2: hit = !event_s && prev;
    default: hit = event_s != prev;
  endcase
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin events <= 0; prev <= 0; end
    else begin events <= events + hit; prev <= event_s; end
  wire parity = events % 2;
  wire par_d;
  DW_sync_ref #(1, f_sync_type, tst_mode) u_s (clk_d, rst_d_n, init_d_n, parity, test, par_d);
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin seen <= 0; outq <= 0; end
    else begin seen <= par_d; outq <= (par_d != seen); end
  assign event_d = (reg_event == 1) ? outq : (par_d != seen);
endmodule

// The count itself, in binary, through the delay line (no Gray code).
module DW_gray_sync_ref #(parameter width = 8, parameter offset = 0,
                          parameter reg_count_d = 1, parameter f_sync_type = 2,
                          parameter tst_mode = 0, parameter verif_en = 2,
                          parameter pipe_delay = 0, parameter reg_count_s = 1,
                          parameter reg_offset_count_s = 1) (
  input clk_s, rst_s_n, init_s_n, en_s,
  output [width-1:0] count_s, offset_count_s,
  input clk_d, rst_d_n, init_d_n,
  output [width-1:0] count_d, input test);
  localparam integer M = (1 << width) - 2 * offset;   // counter modulus
  integer c, p0, p1, p2, cdq;
  wire signed [31:0] c_next = en_s ? (c + 1) % M : c;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin c <= 0; p0 <= 0; p1 <= 0; p2 <= 0; end
    else begin c <= c_next; p0 <= c_next; p1 <= p0; p2 <= p1; end
  assign count_s        = reg_count_s ? c : c_next;
  assign offset_count_s = (reg_offset_count_s ? c : c_next) + offset;
  wire [width-1:0] launch = (pipe_delay == 0) ? p0 : (pipe_delay == 1) ? p1 : p2;
  wire [width-1:0] arrived;
  DW_sync_ref #(width, f_sync_type, tst_mode) u_s (clk_d, rst_d_n, init_d_n, launch, test, arrived);
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) cdq <= 0; else cdq <= arrived;
  assign count_d = (reg_count_d == 1) ? cdq : arrived;
endmodule

// Coordinated clear: explicit source and destination state machines.
module DW_reset_sync_ref #(parameter f_sync_type = 2, parameter r_sync_type = 2,
                           parameter clk_d_faster = 1, parameter reg_in_prog = 1,
                           parameter tst_mode = 0, parameter verif_en = 1) (
  input clk_s, rst_s_n, init_s_n, clr_s,
  output clr_sync_s, clr_in_prog_s, clr_cmplt_s,
  input clk_d, rst_d_n, init_d_n, clr_d,
  output clr_in_prog_d, clr_sync_d, clr_cmplt_d, input test);
  localparam IDLE = 0, REQ = 1, WAIT = 2;
  integer s_state;
  reg s_pulse, s_done;
  wire ack_seen, dreq_seen;
  wire start  = (s_state == IDLE) && (clr_s || dreq_seen);
  wire finish = (s_state == WAIT) && !ack_seen;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin s_state <= IDLE; s_pulse <= 0; s_done <= 0; end
    else begin
      s_pulse <= start; s_done <= finish;
      case (s_state)
        IDLE: if (start) s_state <= REQ;
        REQ:  if (ack_seen) s_state <= WAIT;
        WAIT: if (!ack_seen) s_state <= IDLE;
      endcase
    end
  assign clr_sync_s    = s_pulse;
  assign clr_cmplt_s   = s_done;
  assign clr_in_prog_s = (s_state != IDLE) || (!reg_in_prog && start);
  wire req_level = (s_state == REQ);
  wire req_seen;
  reg  acked, d_pending;
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin acked <= 0; d_pending <= 0; end
    else begin
      acked <= req_seen;
      if (req_seen && !acked) d_pending <= 0;
      else if (clr_d && !acked && !req_seen) d_pending <= 1;
    end
  assign clr_sync_d    = req_seen && !acked;
  assign clr_cmplt_d   = !req_seen && acked;
  assign clr_in_prog_d = acked || (!reg_in_prog && req_seen);
  DW_sync_ref #(1, f_sync_type, tst_mode) u_f (clk_d, rst_d_n, init_d_n, req_level, test, req_seen);
  DW_sync_ref #(2, r_sync_type, tst_mode) u_r (clk_s, rst_s_n, init_s_n, {d_pending, acked}, test,
                                               {dreq_seen, ack_seen});
endmodule

// Each send numbered; the destination delivers the latest numbered word.
module DW_data_sync_na_ref #(parameter width = 8, parameter f_sync_type = 2,
                             parameter tst_mode = 0, parameter verif_en = 2) (
  input clk_s, rst_s_n, init_s_n, send_s, input [width-1:0] data_s,
  input clk_d, rst_d_n, init_d_n, test,
  output data_avail_d, output [width-1:0] data_d);
  integer sends;
  reg [width-1:0] latched, outw;
  reg seen, avail;
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin sends <= 0; latched <= 0; end
    else if (send_s) begin sends <= sends + 1; latched <= data_s; end
  wire par = sends % 2;
  wire par_d;
  DW_sync_ref #(1, f_sync_type, tst_mode) u_s (clk_d, rst_d_n, init_d_n, par, test, par_d);
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin seen <= 0; avail <= 0; outw <= 0; end
    else begin
      seen <= par_d; avail <= (par_d != seen);
      if (par_d != seen) outw <= latched;
    end
  assign data_avail_d = avail;
  assign data_d = outw;
endmodule

// Source as a state machine (IDLE / BUSY / BUSY+PENDING), transfers counted.
module DW_data_sync_ref #(parameter width = 8, parameter pend_mode = 0,
                          parameter ack_delay = 1, parameter f_sync_type = 2,
                          parameter r_sync_type = 2, parameter tst_mode = 0,
                          parameter verif_en = 1, parameter send_mode = 0) (
  input clk_s, rst_s_n, init_s_n, send_s, input [width-1:0] data_s,
  input clk_d, rst_d_n, init_d_n, test,
  output empty_s, full_s, done_s, data_avail_d, output [width-1:0] data_d);
  localparam IDLE = 0, BUSY = 1, BUSY_P = 2;
  integer state, launched, acks_seen;
  reg [width-1:0] cur, nxt, outw;
  reg prev, done, seen, avail;
  reg snd;
  always @* case (send_mode)
    0: snd = send_s;
    1: snd = send_s && !prev;
    2: snd = !send_s && prev;
    default: snd = send_s != prev;
  endcase
  wire ack_par;
  wire acked = (ack_par != (acks_seen % 2));
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin
      state <= IDLE; launched <= 0; acks_seen <= 0; cur <= 0; nxt <= 0; prev <= 0; done <= 0;
    end else begin
      prev <= send_s;
      if (acked) acks_seen <= acks_seen + 1;
      done <= acked && state != IDLE;
      case (state)
        IDLE: if (snd) begin cur <= data_s; launched <= launched + 1; state <= BUSY; end
        BUSY: if (acked) begin
                if (snd) begin cur <= data_s; launched <= launched + 1; end
                else state <= IDLE;
              end else if (snd && pend_mode == 1) begin nxt <= data_s; state <= BUSY_P; end
        BUSY_P: if (acked) begin
                  cur <= nxt; launched <= launched + 1;
                  if (snd) nxt <= data_s; else state <= BUSY;
                end
      endcase
    end
  assign empty_s = (state == IDLE);
  assign full_s  = (state == BUSY_P) || (state == BUSY && pend_mode == 0);
  assign done_s  = done;
  wire par = launched % 2;
  wire par_d;
  DW_sync_ref #(1, f_sync_type, tst_mode) u_f (clk_d, rst_d_n, init_d_n, par, test, par_d);
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin seen <= 0; avail <= 0; outw <= 0; end
    else begin
      seen <= par_d; avail <= (par_d != seen);
      if (par_d != seen) outw <= cur;
    end
  assign data_avail_d = avail;
  assign data_d = outw;
  DW_sync_ref #(1, r_sync_type, tst_mode) u_r (clk_s, rst_s_n, init_s_n,
                                               ack_delay ? seen : par_d, test, ack_par);
endmodule

module DW_pulseack_sync_ref #(parameter reg_event = 1, parameter reg_ack = 1,
                              parameter ack_delay = 0, parameter f_sync_type = 2,
                              parameter r_sync_type = 2, parameter tst_mode = 0,
                              parameter verif_en = 1, parameter pulse_mode = 0) (
  input clk_s, rst_s_n, init_s_n, event_s, clk_d, rst_d_n, init_d_n, test,
  output busy_s, ack_s, event_d);
  integer sent, acks;
  reg prev, busy, ackq, seen, evq;
  reg hit;
  always @* case (pulse_mode)
    0: hit = event_s;
    1: hit = event_s && !prev;
    2: hit = !event_s && prev;
    default: hit = event_s != prev;
  endcase
  wire ack_par;
  wire acked = (ack_par != (acks % 2));
  always @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n || !init_s_n) begin sent <= 0; acks <= 0; prev <= 0; busy <= 0; ackq <= 0; end
    else begin
      prev <= event_s;
      if (hit && !busy) sent <= sent + 1;
      if (acked) acks <= acks + 1;
      busy <= (hit && !busy) || (busy && !acked);
      ackq <= acked;
    end
  assign busy_s = busy;
  assign ack_s = reg_ack ? ackq : acked;
  wire par = sent % 2;
  wire par_d;
  DW_sync_ref #(1, f_sync_type, tst_mode) u_f (clk_d, rst_d_n, init_d_n, par, test, par_d);
  always @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n || !init_d_n) begin seen <= 0; evq <= 0; end
    else begin seen <= par_d; evq <= (par_d != seen); end
  assign event_d = reg_event ? evq : (par_d != seen);
  DW_sync_ref #(1, r_sync_type, tst_mode) u_r (clk_s, rst_s_n, init_s_n,
                                               ack_delay ? seen : par_d, test, ack_par);
endmodule

// ------------------------------------------------- asymmetric FIFOs ----

// Staged subwords as a list, RAM words as a queue (q[0] oldest), the read
// position inside the oldest word as an integer.
module DW_asymfifo_s1_sf_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                               parameter depth = 8, parameter ae_level = 4,
                               parameter af_level = 4, parameter err_mode = 1,
                               parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  output empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd,
  output [data_out_width-1:0] data_out);
  localparam integer W = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K = W / N;
  reg [W-1:0] q [0:depth-1];
  reg [N-1:0] part [0:K-1];
  integer n, c, r, i, b;
  reg err, bad, wpop, room, wr;
  reg [W-1:0] word;
  task assemble(input integer upto, input with_in); begin   // part[0..upto-1] (+ data_in)
    word = 0;
    for (i = 0; i < K; i = i + 1)
      for (b = 0; b < N; b = b + 1)
        word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] =
          (i < upto) ? part[i][b] : (with_in && i == upto) ? data_in[b] : 1'b0;
  end endtask
  task step; begin
    bad = 0; wr = 0;
    if (data_in_width > data_out_width) wpop = !pop_req_n && n > 0 && r == K - 1;
    else                                wpop = !pop_req_n && n > 0;
    if (!pop_req_n && n == 0) bad = 1;
    room = (n < depth) || wpop;
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        if (room) begin
          assemble(c, 0); wr = 1;
          if (!push_req_n) begin part[0] <= data_in; c <= 1; end else c <= 0;
        end else bad = 1;
      end else if (!push_req_n) begin
        if (c < K - 1) begin part[c] <= data_in; c <= c + 1; end
        else if (room) begin assemble(c, 1); wr = 1; c <= 0; end
        else bad = 1;
      end
    end else if (!push_req_n) begin
      if (room) begin word = data_in; wr = 1; end else bad = 1;
    end
    if (wpop) for (i = 0; i < depth - 1; i = i + 1) q[i] <= q[i+1];
    if (wr) q[wpop ? n - 1 : n] <= word;
    n <= n + wr - wpop;
    if (data_in_width > data_out_width && !pop_req_n && n > 0) r <= (r == K - 1) ? 0 : r + 1;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin
    n <= 0; c <= 0; r <= 0; err <= 0;
    for (i = 0; i < depth; i = i + 1) q[i] <= 0;
  end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  reg [data_out_width-1:0] dout;
  always @* begin
    dout = 0;
    for (b = 0; b < data_out_width; b = b + 1)
      dout[b] = (data_in_width > data_out_width)
              ? q[0][((byte_order == 0) ? (K - 1 - r) : r) * N + b] : q[0][b];
  end
  assign data_out = dout;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);
  assign almost_full = (n + af_level >= depth);
  assign ram_full = (n == depth);
  assign full = (n == depth) && (data_in_width >= data_out_width || c == K - 1);
  assign part_wd = (data_in_width < data_out_width) && c > 0;
  assign error = err;
endmodule

// Controller: the same model with a head index instead of the word queue;
// data_out is cut from the external rd_data.
module DW_asymfifoctl_s1_sf_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                                  parameter depth = 8, parameter ae_level = 4,
                                  parameter af_level = 4, parameter err_mode = 1,
                                  parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  input [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] rd_data,
  output we_n, empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd,
  output [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] wr_data,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr,
  output [data_out_width-1:0] data_out);
  localparam integer W = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K = W / N;
  reg [K*N-1:0] part;               // staged subword i at part[i*N +: N]
  integer head, n, c, r, i, b;
  reg err, bad, wpop, room, wr;
  reg [W-1:0] word;
  // Combinational view of this cycle (the same decisions the step applies).
  always @* begin
    bad = 0; wr = 0; word = 0;
    if (data_in_width > data_out_width) wpop = !pop_req_n && n > 0 && r == K - 1;
    else                                wpop = !pop_req_n && n > 0;
    if (!pop_req_n && n == 0) bad = 1;
    room = (n < depth) || wpop;
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        for (i = 0; i < K; i = i + 1) for (b = 0; b < N; b = b + 1)
          word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] = (i < c) ? part[i*N + b] : 1'b0;
        if (room) wr = 1; else bad = 1;
      end else if (!push_req_n && c == K - 1) begin
        for (i = 0; i < K; i = i + 1) for (b = 0; b < N; b = b + 1)
          word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] = (i < c) ? part[i*N + b] : data_in[b];
        if (room) wr = 1; else bad = 1;
      end
    end else begin
      word = data_in;
      if (!push_req_n) begin if (room) wr = 1; else bad = 1; end
    end
  end
  task step; begin
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        if (wr) begin if (!push_req_n) begin part[N-1:0] <= data_in; c <= 1; end else c <= 0; end
      end else if (!push_req_n) begin
        if (c < K - 1) begin part[c*N +: N] <= data_in; c <= c + 1; end
        else if (wr) c <= 0;
      end
    end
    if (wpop) head <= (head + 1) % depth;
    n <= n + wr - wpop;
    if (data_in_width > data_out_width && !pop_req_n && n > 0) r <= (r == K - 1) ? 0 : r + 1;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin head <= 0; n <= 0; c <= 0; r <= 0; err <= 0; end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  reg [data_out_width-1:0] dout;
  always @* begin
    dout = 0;
    for (b = 0; b < data_out_width; b = b + 1)
      dout[b] = (data_in_width > data_out_width)
              ? rd_data[((byte_order == 0) ? (K - 1 - r) : r) * N + b] : rd_data[b];
  end
  assign data_out = dout;
  assign we_n = !wr;
  assign wr_data = word;
  assign rd_addr = head;
  assign wr_addr = (head + n) % depth;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);
  assign almost_full = (n + af_level >= depth);
  assign ram_full = (n == depth);
  assign full = (n == depth) && (data_in_width >= data_out_width || c == K - 1);
  assign part_wd = (data_in_width < data_out_width) && c > 0;
  assign error = err;
endmodule

// _df variants: the _sf models with the levels from ports
// (almost_empty = n <= ae_level, almost_full = n >= af_thresh).

module DW_asymfifo_s1_df_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                               parameter depth = 8, parameter err_mode = 1,
                               parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  output empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd,
  output [data_out_width-1:0] data_out);
  localparam integer W = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K = W / N;
  reg [W-1:0] q [0:depth-1];
  reg [N-1:0] part [0:K-1];
  integer n, c, r, i, b;
  reg err, bad, wpop, room, wr;
  reg [W-1:0] word;
  task assemble(input integer upto, input with_in); begin   // part[0..upto-1] (+ data_in)
    word = 0;
    for (i = 0; i < K; i = i + 1)
      for (b = 0; b < N; b = b + 1)
        word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] =
          (i < upto) ? part[i][b] : (with_in && i == upto) ? data_in[b] : 1'b0;
  end endtask
  task step; begin
    bad = 0; wr = 0;
    if (data_in_width > data_out_width) wpop = !pop_req_n && n > 0 && r == K - 1;
    else                                wpop = !pop_req_n && n > 0;
    if (!pop_req_n && n == 0) bad = 1;
    room = (n < depth) || wpop;
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        if (room) begin
          assemble(c, 0); wr = 1;
          if (!push_req_n) begin part[0] <= data_in; c <= 1; end else c <= 0;
        end else bad = 1;
      end else if (!push_req_n) begin
        if (c < K - 1) begin part[c] <= data_in; c <= c + 1; end
        else if (room) begin assemble(c, 1); wr = 1; c <= 0; end
        else bad = 1;
      end
    end else if (!push_req_n) begin
      if (room) begin word = data_in; wr = 1; end else bad = 1;
    end
    if (wpop) for (i = 0; i < depth - 1; i = i + 1) q[i] <= q[i+1];
    if (wr) q[wpop ? n - 1 : n] <= word;
    n <= n + wr - wpop;
    if (data_in_width > data_out_width && !pop_req_n && n > 0) r <= (r == K - 1) ? 0 : r + 1;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin
    n <= 0; c <= 0; r <= 0; err <= 0;
    for (i = 0; i < depth; i = i + 1) q[i] <= 0;
  end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  reg [data_out_width-1:0] dout;
  always @* begin
    dout = 0;
    for (b = 0; b < data_out_width; b = b + 1)
      dout[b] = (data_in_width > data_out_width)
              ? q[0][((byte_order == 0) ? (K - 1 - r) : r) * N + b] : q[0][b];
  end
  assign data_out = dout;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);
  assign almost_full = (n >= af_thresh);
  assign ram_full = (n == depth);
  assign full = (n == depth) && (data_in_width >= data_out_width || c == K - 1);
  assign part_wd = (data_in_width < data_out_width) && c > 0;
  assign error = err;
endmodule

module DW_asymfifoctl_s1_df_ref #(parameter data_in_width = 8, parameter data_out_width = 16,
                                  parameter depth = 8, parameter err_mode = 1,
                                  parameter rst_mode = 1, parameter byte_order = 0) (
  input clk, rst_n, push_req_n, flush_n, pop_req_n, diag_n,
  input [data_in_width-1:0] data_in,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] ae_level, af_thresh,
  input [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] rd_data,
  output we_n, empty, almost_empty, half_full, almost_full, full, ram_full, error, part_wd,
  output [((data_in_width > data_out_width) ? data_in_width : data_out_width)-1:0] wr_data,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr, rd_addr,
  output [data_out_width-1:0] data_out);
  localparam integer W = (data_in_width > data_out_width) ? data_in_width : data_out_width;
  localparam integer N = (data_in_width > data_out_width) ? data_out_width : data_in_width;
  localparam integer K = W / N;
  reg [K*N-1:0] part;               // staged subword i at part[i*N +: N]
  integer head, n, c, r, i, b;
  reg err, bad, wpop, room, wr;
  reg [W-1:0] word;
  // Combinational view of this cycle (the same decisions the step applies).
  always @* begin
    bad = 0; wr = 0; word = 0;
    if (data_in_width > data_out_width) wpop = !pop_req_n && n > 0 && r == K - 1;
    else                                wpop = !pop_req_n && n > 0;
    if (!pop_req_n && n == 0) bad = 1;
    room = (n < depth) || wpop;
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        for (i = 0; i < K; i = i + 1) for (b = 0; b < N; b = b + 1)
          word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] = (i < c) ? part[i*N + b] : 1'b0;
        if (room) wr = 1; else bad = 1;
      end else if (!push_req_n && c == K - 1) begin
        for (i = 0; i < K; i = i + 1) for (b = 0; b < N; b = b + 1)
          word[((byte_order == 0) ? (K - 1 - i) : i) * N + b] = (i < c) ? part[i*N + b] : data_in[b];
        if (room) wr = 1; else bad = 1;
      end
    end else begin
      word = data_in;
      if (!push_req_n) begin if (room) wr = 1; else bad = 1; end
    end
  end
  task step; begin
    if (data_in_width < data_out_width) begin
      if (!flush_n && c > 0) begin
        if (wr) begin if (!push_req_n) begin part[N-1:0] <= data_in; c <= 1; end else c <= 0; end
      end else if (!push_req_n) begin
        if (c < K - 1) begin part[c*N +: N] <= data_in; c <= c + 1; end
        else if (wr) c <= 0;
      end
    end
    if (wpop) head <= (head + 1) % depth;
    n <= n + wr - wpop;
    if (data_in_width > data_out_width && !pop_req_n && n > 0) r <= (r == K - 1) ? 0 : r + 1;
    err <= (err_mode == 2) ? bad : (err | bad);
  end endtask
  task clear; begin head <= 0; n <= 0; c <= 0; r <= 0; err <= 0; end endtask
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  reg [data_out_width-1:0] dout;
  always @* begin
    dout = 0;
    for (b = 0; b < data_out_width; b = b + 1)
      dout[b] = (data_in_width > data_out_width)
              ? rd_data[((byte_order == 0) ? (K - 1 - r) : r) * N + b] : rd_data[b];
  end
  assign data_out = dout;
  assign we_n = !wr;
  assign wr_data = word;
  assign rd_addr = head;
  assign wr_addr = (head + n) % depth;
  assign empty = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full = (2 * n >= depth);
  assign almost_full = (n >= af_thresh);
  assign ram_full = (n == depth);
  assign full = (n == depth) && (data_in_width >= data_out_width || c == K - 1);
  assign part_wd = (data_in_width < data_out_width) && c > 0;
  assign error = err;
endmodule
