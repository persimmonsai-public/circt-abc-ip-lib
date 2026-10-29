// Reference models for the coding / CRC / LFSR / counter / arbiter family
// (doc/families/code.md), compared cycle by cycle with the implementation
// by random simulation. Simulation only (Icarus): written with functions,
// integers and loops, and differently from the RTL where that is
// possible -- the LFSR keeps its taps as a list of tap numbers, the CRC
// drains bit by bit from a queue, the FCFS arbiter stamps arrival times.
// The 8b/10b reference models are generated from Python by
// flow/hooks/code_fam.py.

// ---------------------------------------------------------------- LFSR
// One LFSR step (XNOR Fibonacci, taps numbered 1..width, see
// rtl/dw/cip_lfsr_next.v). Taps listed independently of the RTL's masks.
module code_lfsr_ref_step #(parameter width = 8) (
  input [width-1:0] q, output reg [width-1:0] up, output reg [width-1:0] dn);
  integer t1, t2, t3, t4;
  reg fb, top;
  always @* begin
    case (width)
       1: begin t1 = 1; t2 = 0; t3 = 0; t4 = 0; end
       2: begin t1 = 2; t2 = 1; t3 = 0; t4 = 0; end
       3: begin t1 = 3; t2 = 2; t3 = 0; t4 = 0; end
       4: begin t1 = 4; t2 = 3; t3 = 0; t4 = 0; end
       5: begin t1 = 5; t2 = 3; t3 = 0; t4 = 0; end
       6: begin t1 = 6; t2 = 5; t3 = 0; t4 = 0; end
       7: begin t1 = 7; t2 = 6; t3 = 0; t4 = 0; end
       8: begin t1 = 8; t2 = 7; t3 = 6; t4 = 1; end
       9: begin t1 = 9; t2 = 5; t3 = 0; t4 = 0; end
      10: begin t1 = 10; t2 = 7; t3 = 0; t4 = 0; end
      11: begin t1 = 11; t2 = 9; t3 = 0; t4 = 0; end
      12: begin t1 = 12; t2 = 11; t3 = 10; t4 = 4; end
      13: begin t1 = 13; t2 = 12; t3 = 11; t4 = 8; end
      14: begin t1 = 14; t2 = 13; t3 = 12; t4 = 2; end
      15: begin t1 = 15; t2 = 14; t3 = 0; t4 = 0; end
      16: begin t1 = 16; t2 = 15; t3 = 13; t4 = 4; end
      17: begin t1 = 17; t2 = 14; t3 = 0; t4 = 0; end
      18: begin t1 = 18; t2 = 11; t3 = 0; t4 = 0; end
      19: begin t1 = 19; t2 = 18; t3 = 17; t4 = 14; end
      20: begin t1 = 20; t2 = 17; t3 = 0; t4 = 0; end
      21: begin t1 = 21; t2 = 19; t3 = 0; t4 = 0; end
      22: begin t1 = 22; t2 = 21; t3 = 0; t4 = 0; end
      23: begin t1 = 23; t2 = 18; t3 = 0; t4 = 0; end
      24: begin t1 = 24; t2 = 23; t3 = 22; t4 = 17; end
      25: begin t1 = 25; t2 = 22; t3 = 0; t4 = 0; end
      26: begin t1 = 26; t2 = 25; t3 = 24; t4 = 20; end
      27: begin t1 = 27; t2 = 26; t3 = 25; t4 = 22; end
      28: begin t1 = 28; t2 = 25; t3 = 0; t4 = 0; end
      29: begin t1 = 29; t2 = 27; t3 = 0; t4 = 0; end
      30: begin t1 = 30; t2 = 29; t3 = 28; t4 = 7; end
      31: begin t1 = 31; t2 = 28; t3 = 0; t4 = 0; end
      32: begin t1 = 32; t2 = 31; t3 = 30; t4 = 10; end
      33: begin t1 = 33; t2 = 20; t3 = 0; t4 = 0; end
      34: begin t1 = 34; t2 = 33; t3 = 32; t4 = 7; end
      35: begin t1 = 35; t2 = 33; t3 = 0; t4 = 0; end
      36: begin t1 = 36; t2 = 25; t3 = 0; t4 = 0; end
      37: begin t1 = 37; t2 = 36; t3 = 35; t4 = 28; end
      38: begin t1 = 38; t2 = 37; t3 = 35; t4 = 25; end
      39: begin t1 = 39; t2 = 35; t3 = 0; t4 = 0; end
      40: begin t1 = 40; t2 = 39; t3 = 38; t4 = 5; end
      41: begin t1 = 41; t2 = 38; t3 = 0; t4 = 0; end
      42: begin t1 = 42; t2 = 41; t3 = 40; t4 = 13; end
      43: begin t1 = 43; t2 = 42; t3 = 41; t4 = 31; end
      44: begin t1 = 44; t2 = 43; t3 = 41; t4 = 6; end
      45: begin t1 = 45; t2 = 44; t3 = 42; t4 = 41; end
      46: begin t1 = 46; t2 = 45; t3 = 43; t4 = 37; end
      47: begin t1 = 47; t2 = 42; t3 = 0; t4 = 0; end
      48: begin t1 = 48; t2 = 47; t3 = 45; t4 = 20; end
      49: begin t1 = 49; t2 = 40; t3 = 0; t4 = 0; end
      50: begin t1 = 50; t2 = 49; t3 = 48; t4 = 34; end
      default: begin t1 = 0; t2 = 0; t3 = 0; t4 = 0; end
    endcase
    fb = 1'b1;                                   // XNOR = inverted XOR
    if (t1 > 0) fb = fb ^ q[t1-1];
    if (t2 > 0) fb = fb ^ q[t2-1];
    if (t3 > 0) fb = fb ^ q[t3-1];
    if (t4 > 0) fb = fb ^ q[t4-1];
    up = (q << 1) | fb;
    // backwards: previous state p has p[width-2:0] = q[width-1:1]; tap
    // t < width reads p[t-1] = q[t]; solve the XNOR for p[width-1]
    top = ~q[0];
    if (t2 > 0) top = top ^ q[t2];
    if (t3 > 0) top = top ^ q[t3];
    if (t4 > 0) top = top ^ q[t4];
    if (width == 1) dn = ~q;
    else dn = (q >> 1) | (top << (width - 1));
  end
endmodule

module DW03_lfsr_load_ref #(parameter width = 8) (
  input [width-1:0] data, input load, cen, clk, reset, output reg [width-1:0] count);
  wire [width-1:0] u, d;
  code_lfsr_ref_step #(width) s (.q(count), .up(u), .dn(d));
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)     count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= u;
endmodule

module DW03_lfsr_scnto_ref #(parameter width = 8, parameter count_to = 8) (
  input [width-1:0] data, input load, cen, clk, reset,
  output reg [width-1:0] count, output tercnt);
  wire [width-1:0] u, d;
  code_lfsr_ref_step #(width) s (.q(count), .up(u), .dn(d));
  assign tercnt = (count == count_to % (1 << width));
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)     count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= tercnt ? 0 : u;
endmodule

module DW03_lfsr_dcnto_ref #(parameter width = 8) (
  input [width-1:0] data, count_to, input load, cen, clk, reset,
  output reg [width-1:0] count, output tercnt);
  wire [width-1:0] u, d;
  code_lfsr_ref_step #(width) s (.q(count), .up(u), .dn(d));
  assign tercnt = (count == count_to);
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)     count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= tercnt ? 0 : u;
endmodule

module DW03_lfsr_updn_ref #(parameter width = 8) (
  input updn, cen, clk, reset, output reg [width-1:0] count, output tercnt);
  wire [width-1:0] u, d;
  code_lfsr_ref_step #(width) s (.q(count), .up(u), .dn(d));
  // up: the state whose successor is 0; down: 0 itself
  assign tercnt = updn ? (u == 0) : (count == 0);
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)    count <= 0;
    else if (cen == 1'b1) count <= updn ? u : d;
endmodule

// ------------------------------------------------------- binary counters
module DW03_bictr_dcnto_ref #(parameter width = 8) (
  input [width-1:0] data, count_to, input up_dn, load, cen, clk, reset,
  output reg [width-1:0] count, output tercnt);
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)     count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= (up_dn == 1'b1) ? count + 1 : count - 1;
  assign tercnt = (count == count_to);
endmodule

module DW03_bictr_decode_ref #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset,
  output [(1<<width)-1:0] count_dec, output tercnt);
  reg [width-1:0] count;
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)     count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= (up_dn == 1'b1) ? count + 1 : count - 1;
  assign count_dec = {{((1<<width)-1){1'b0}}, 1'b1} << count;
  assign tercnt = (up_dn == 1'b1) ? (count == {width{1'b1}}) : (count == 0);
endmodule

// ----------------------------------------------------------------- CRC
module DW_crc_s_ref #(parameter data_width = 16, parameter poly_size = 16,
                      parameter crc_cfg = 7, parameter bit_order = 3,
                      parameter poly_coef0 = 4129, parameter poly_coef1 = 0,
                      parameter poly_coef2 = 0, parameter poly_coef3 = 0) (
  input clk, rst_n, init_n, enable, drain, ld_crc_n,
  input [data_width-1:0] data_in, input [poly_size-1:0] crc_in,
  output draining, drain_done, crc_ok,
  output [data_width-1:0] data_out, output [poly_size-1:0] crc_out);
  localparam W = data_width, N = poly_size;
  localparam [63:0] POLY = (64'd1 * poly_coef0) | ((64'd1 * poly_coef1) << 16)
                         | ((64'd1 * poly_coef2) << 32) | ((64'd1 * poly_coef3) << 48);
  localparam ND = (N + W - 1) / W;
  reg [63:0] xp, init;
  integer k;
  initial begin
    init = (crc_cfg & 1) ? ~64'd0 : 64'd0;
    case ((crc_cfg >> 1) & 3)
      0: xp = 0; 1: xp = ~64'd0; 2: xp = 64'h5555555555555555; default: xp = 64'hAAAAAAAAAAAAAAAA;
    endcase
  end
  // stream position -> data bit
  function integer sbit(input integer j);
    integer g;
    begin
      g = (W % 8 == 0) ? 8 : W;
      case (bit_order)
        0: sbit = W - 1 - j;
        1: sbit = j;
        2: sbit = W - (j / g) * g - g + (j % g);
        default: sbit = (j / g) * g + g - 1 - (j % g);
      endcase
    end
  endfunction
  function [63:0] absorb(input [63:0] r, input [63:0] w);
    integer j; reg f;
    begin
      absorb = r;
      for (j = 0; j < W; j = j + 1) begin
        f = absorb[N-1] ^ w[sbit(j)];
        absorb = (absorb << 1) & ((64'd1 << N) - 1);
        if (f) absorb = absorb ^ (POLY & ((64'd1 << N) - 1));
      end
    end
  endfunction
  function [63:0] orient(input [63:0] v);
    integer i;
    begin
      orient = 0;
      for (i = 0; i < N; i = i + 1)
        orient[i] = (bit_order == 1 || bit_order == 2) ? v[N-1-i] : v[i];
    end
  endfunction
  reg [63:0] R;
  reg [63:0] dq;           // drain queue, next bit at dq[N-1]; dleft bits left
  integer dleft, cyc_left;
  reg done;
  reg [63:0] dword;
  always @* begin
    dword = 0;
    for (k = 0; k < W; k = k + 1)
      dword[sbit(k)] = (k < dleft) ? dq[N-1-k] : 1'b0;
  end
  // residual: zero register fed with XOROUT's bits, highest first
  reg [63:0] res; integer m; reg f2;
  always @* begin
    res = 0;
    for (m = 0; m < N; m = m + 1) begin
      f2 = res[N-1] ^ xp[N-1-m];
      res = (res << 1) & ((64'd1 << N) - 1);
      if (f2) res = res ^ (POLY & ((64'd1 << N) - 1));
    end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      R <= init & ((64'd1 << N) - 1); dleft <= 0; cyc_left <= 0; done <= 0; dq <= 0;
    end else if (enable) begin
      if (cyc_left > 0) begin
        R <= absorb(R, dword); dq <= dq << W; dleft <= (dleft > W) ? dleft - W : 0;
        cyc_left <= cyc_left - 1; done <= (cyc_left == 1);
      end else if (!ld_crc_n) begin
        R <= (orient(crc_in) ^ xp) & ((64'd1 << N) - 1); done <= 0;
      end else if (drain) begin
        dq <= R ^ xp; dleft <= N; cyc_left <= ND; done <= 0;
      end else begin
        R <= absorb(R, data_in); done <= 0;
      end
    end
  assign draining   = (cyc_left > 0);
  assign drain_done = done;
  assign data_out   = (cyc_left > 0) ? dword[W-1:0] : data_in;
  assign crc_out    = orient(R ^ xp);
  assign crc_ok     = (R[N-1:0] == res[N-1:0]);
endmodule

// ------------------------------------------------------------ arbiters
// Common shape: a decision from the effective requests and the owner
// (the previous decision's grantee, -1 for none), registered or not.
module DW_arb_sp_ref #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                       parameter output_mode = 1) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, lock, mask,
  output parked, granted, locked, output [n-1:0] grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index);
  integer owner, w, i;
  reg [n-1:0] req, gd, gq; reg pd, ad, ld, pq, aq, lq; integer xd, xq;
  always @* begin
    req = enable ? (request & ~mask) : 0;
    ld = enable && owner >= 0 && lock[owner] === 1'b1;
    w = -1;
    if (ld) w = owner;
    else for (i = n - 1; i >= 0; i = i - 1) if (req[i]) w = i;
    ad = (w >= 0); pd = park_mode && !ad;
    gd = 0; xd = 0;
    if (ad) begin gd[w] = 1; xd = w; end
    else if (pd) begin gd[park_index] = 1; xd = park_index; end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      owner <= -1; gq <= park_mode ? (1 << park_index) : 0; xq <= park_mode ? park_index : 0;
      pq <= park_mode; aq <= 0; lq <= 0;
    end else begin
      owner <= w; gq <= gd; xq <= xd; pq <= pd; aq <= ad; lq <= ld;
    end
  assign grant = output_mode ? gq : gd;
  assign grant_index = output_mode ? xq : xd;
  assign parked = output_mode ? pq : pd;
  assign granted = output_mode ? aq : ad;
  assign locked = output_mode ? lq : ld;
endmodule

module DW_arb_dp_ref #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                       parameter output_mode = 1) (
  input clk, rst_n, init_n, enable, input [n-1:0] request,
  input [n*((n > 1) ? $clog2(n) : 1)-1:0] prior, input [n-1:0] lock, mask,
  output parked, granted, locked, output [n-1:0] grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index);
  localparam IW = (n > 1) ? $clog2(n) : 1;
  integer owner, w, i, pi, pw;
  reg [n-1:0] req, gd, gq; reg pd, ad, ld, pq, aq, lq; integer xd, xq;
  always @* begin
    req = enable ? (request & ~mask) : 0;
    ld = enable && owner >= 0 && lock[owner] === 1'b1;
    w = -1; pw = 0;
    if (ld) w = owner;
    else for (i = 0; i < n; i = i + 1) begin
      pi = (prior >> (i * IW)) & ((1 << IW) - 1);
      if (req[i] && (w < 0 || pi < pw)) begin w = i; pw = pi; end
    end
    ad = (w >= 0); pd = park_mode && !ad;
    gd = 0; xd = 0;
    if (ad) begin gd[w] = 1; xd = w; end
    else if (pd) begin gd[park_index] = 1; xd = park_index; end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      owner <= -1; gq <= park_mode ? (1 << park_index) : 0; xq <= park_mode ? park_index : 0;
      pq <= park_mode; aq <= 0; lq <= 0;
    end else begin
      owner <= w; gq <= gd; xq <= xd; pq <= pd; aq <= ad; lq <= ld;
    end
  assign grant = output_mode ? gq : gd;
  assign grant_index = output_mode ? xq : xd;
  assign parked = output_mode ? pq : pd;
  assign granted = output_mode ? aq : ad;
  assign locked = output_mode ? lq : ld;
endmodule

module DW_arb_2t_ref #(parameter n = 4, parameter p_width = 2, parameter park_mode = 1,
                       parameter park_index = 0, parameter output_mode = 1) (
  input clk, rst_n, init_n, enable, input [n-1:0] request,
  input [n*p_width-1:0] prior, input [n-1:0] lock, mask,
  output parked, granted, locked, output [n-1:0] grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index);
  integer owner, last, w, i, k, best;
  reg [n-1:0] req, gd, gq; reg pd, ad, ld, pq, aq, lq; integer xd, xq;
  // (prior is an argument: always @* does not see what a function reads)
  function integer pr(input [n*p_width-1:0] pv, input integer idx);
    pr = (pv >> (idx * p_width)) & ((1 << p_width) - 1);
  endfunction
  always @* begin
    req = enable ? (request & ~mask) : 0;
    ld = enable && owner >= 0 && lock[owner] === 1'b1;
    w = -1;
    best = 1 << p_width;
    for (i = 0; i < n; i = i + 1) if (req[i] && pr(prior, i) < best) best = pr(prior, i);
    if (ld) w = owner;
    else for (k = n; k >= 1; k = k - 1)          // the last hit is the first after last
      if (req[(last + k) % n] && pr(prior, (last + k) % n) == best) w = (last + k) % n;
    ad = (w >= 0); pd = park_mode && !ad;
    gd = 0; xd = 0;
    if (ad) begin gd[w] = 1; xd = w; end
    else if (pd) begin gd[park_index] = 1; xd = park_index; end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      owner <= -1; last <= n - 1; gq <= park_mode ? (1 << park_index) : 0;
      xq <= park_mode ? park_index : 0; pq <= park_mode; aq <= 0; lq <= 0;
    end else begin
      owner <= w; if (w >= 0) last <= w;
      gq <= gd; xq <= xd; pq <= pd; aq <= ad; lq <= ld;
    end
  assign grant = output_mode ? gq : gd;
  assign grant_index = output_mode ? xq : xd;
  assign parked = output_mode ? pq : pd;
  assign granted = output_mode ? aq : ad;
  assign locked = output_mode ? lq : ld;
endmodule

module DW_arb_fcfs_ref #(parameter n = 4, parameter park_mode = 1, parameter park_index = 0,
                         parameter output_mode = 1) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, lock, mask,
  output parked, granted, locked, output [n-1:0] grant,
  output [((n > 1) ? $clog2(n) : 1)-1:0] grant_index);
  integer owner, w, i, now, ta;
  integer arr [0:n-1];
  reg [n-1:0] req, pend, gd, gq; reg pd, ad, ld, pq, aq, lq; integer xd, xq, tw;
  always @* begin
    req = enable ? (request & ~mask) : 0;
    ld = enable && owner >= 0 && lock[owner] === 1'b1;
    w = -1; tw = 0;
    if (ld) w = owner;
    else if (owner >= 0 && req[owner]) w = owner;
    else for (i = 0; i < n; i = i + 1) if (req[i]) begin
      ta = pend[i] ? arr[i] : now;             // a new request is stamped now
      if (w < 0 || ta < tw) begin w = i; tw = ta; end
    end
    ad = (w >= 0); pd = park_mode && !ad;
    gd = 0; xd = 0;
    if (ad) begin gd[w] = 1; xd = w; end
    else if (pd) begin gd[park_index] = 1; xd = park_index; end
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      owner <= -1; pend <= 0; now <= 0; gq <= park_mode ? (1 << park_index) : 0;
      xq <= park_mode ? park_index : 0; pq <= park_mode; aq <= 0; lq <= 0;
    end else begin
      for (i = 0; i < n; i = i + 1) if (req[i] && !pend[i]) arr[i] <= now;
      pend <= req; now <= now + 1;
      owner <= w; gq <= gd; xq <= xd; pq <= pd; aq <= ad; lq <= ld;
    end
  assign grant = output_mode ? gq : gd;
  assign grant_index = output_mode ? xq : xd;
  assign parked = output_mode ? pq : pd;
  assign granted = output_mode ? aq : ad;
  assign locked = output_mode ? lq : ld;
endmodule

module DW_arb_rr_ref #(parameter n = 4, parameter output_mode = 1, parameter index_mode = 0) (
  input clk, rst_n, init_n, enable, input [n-1:0] request, mask,
  output granted, output [n-1:0] grant,
  output [$clog2(n + (index_mode % 2))-1:0] grant_index);
  localparam IW = $clog2(n + (index_mode % 2));
  integer last, w, k, xd, xq;
  reg [n-1:0] req, gd, gq; reg ad, aq;
  always @* begin
    req = enable ? (request & ~mask) : 0;
    w = -1;
    for (k = n; k >= 1; k = k - 1) if (req[(last + k) % n]) w = (last + k) % n;
    ad = (w >= 0);
    gd = 0; if (ad) gd[w] = 1;
    if (!ad) xd = (index_mode == 3) ? (1 << IW) - 1 : 0;
    else if (index_mode >= 2) xd = w;
    else xd = (w + 1) % (1 << IW);
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n || !init_n) begin
      last <= n - 1; gq <= 0; aq <= 0; xq <= (index_mode == 3) ? (1 << IW) - 1 : 0;
    end else begin
      if (w >= 0) last <= w;
      gq <= gd; aq <= ad; xq <= xd;
    end
  assign grant = output_mode ? gq : gd;
  assign grant_index = output_mode ? xq : xd;
  assign granted = output_mode ? aq : ad;
endmodule
