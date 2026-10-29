// Port-level properties of DW_piped_mac (flow/formal.py), a pipelined
// multiply-accumulate with pipeline management. Derived from the contract in
// rtl/dw/DW_piped_mac.v's header, rtl/dw/cip_lp_pipe.v's header (the shared
// pipeline behaviour), the DW_piped_mac and DW_lp_pipe_mgr rows of
// doc/families/lp.md and doc/ip/DW_piped_mac.md, not from the
// implementation: the only state here is ghost state rebuilt from the ports.
//   C1 (pipe_reg) N = number of 1 bits of pipe_reg (0-3) pipeline registers
//      before the accumulator; the accumulator is the last of the N + 1
//      stages (the output stage); which bit is set makes no difference
//   C2 (flow control, = DW_lp_pipe_mgr stage movement) the output stage is
//      pushed (push_out_n = 0) when it holds data and accept_n = 0; a stage
//      loads when the stage before it (stage 0: launch) holds data and it is
//      empty or its own data leaves at the same edge  -> ghost valid bits
//   C3 (DW_lp_pipe_mgr pipe_full, pipe_ovf) combinational: pipe_full = every
//      stage holds data and the output is not pushed; pipe_ovf = launch &
//      pipe_full (that launch is dropped)
//   C4 (arrive, arrive_id, pipe_census) arrive = acc holds a result not yet
//      pushed, arrive_id = its launch_id; pipe_census = number of stages
//      holding data, zero-extended to 3 bits
//   C5 (accumulation) when an operation enters the accumulator stage:
//      acc <= (clr_acc_n ? acc : 0) + a * b, with a, b and clr_acc_n as
//      sampled with its launch; tc = 1: a * b two's complement,
//      sign-extended; the sum mod 2^acc_width. acc holds between operations
//   C6 (no loss, order) an accepted launch is never lost, enters the
//      accumulator exactly once, after every earlier launch has been
//      pushed, and arrives with its launch_id (one arbitrary accepted launch
//      is tracked, with its operands)
//   C7 (latency, from C2) while accept_n reads 0 nothing stalls: a launch
//      enters the accumulator N cycles after it enters stage 0
//   C8 (no_pm = 1) accept_n is ignored (read as 0): every result is pushed as
//      it arrives, the pipeline never stalls, pipe_full = pipe_ovf = 0
//   C9 (rst_n, init_n) rst_n asynchronous, init_n synchronous, both active
//      low; both empty the pipeline and clear acc; ids cleared by rst_n only
//   op_iso_mode is accepted and ignored (the same properties for any value)
module DW_piped_mac_props #(parameter a_width = 8, parameter b_width = 8,
                            parameter acc_width = 16, parameter tc = 0,
                            parameter pipe_reg = 0, parameter id_width = 1,
                            parameter no_pm = 0, parameter op_iso_mode = 0) (
  input                  clk, rst_n, init_n, clr_acc_n,
  input  [a_width-1:0]   a,
  input  [b_width-1:0]   b,
  input  [acc_width-1:0] acc,
  input                  launch,
  input  [id_width-1:0]  launch_id,
  input                  pipe_full, pipe_ovf, accept_n, arrive,
  input  [id_width-1:0]  arrive_id,
  input                  push_out_n,
  input  [2:0]           pipe_census
);
  localparam integer N  = (pipe_reg & 1) + ((pipe_reg >> 1) & 1) + ((pipe_reg >> 2) & 1); // C1
  localparam integer S  = N + 1;
  localparam integer PW = (S > 1) ? $clog2(S) : 1;          // stage index
  localparam integer XW = (acc_width > a_width + b_width) ? acc_width : a_width + b_width;

  // C5: the a_width + b_width bit product a * b (two's complement when
  // tc = 1), sign- (tc = 1) or zero-extended to acc_width, mod 2^acc_width
  localparam integer P = a_width + b_width;
  function [acc_width-1:0] prod(input [a_width-1:0] x, input [b_width-1:0] y);
    reg [P-1:0]  p;
    reg [XW-1:0] e;
    begin
      // operands extended to P bits, product mod 2^P: exact for both modes
      p = ((tc != 0) ? {{b_width{x[a_width-1]}}, x} : {{b_width{1'b0}}, x})
        * ((tc != 0) ? {{a_width{y[b_width-1]}}, y} : {{a_width{1'b0}}, y});
      e = (tc != 0) ? {{XW{p[P-1]}}, p} : {{XW{1'b0}}, p};
      prod = e[acc_width-1:0];
    end
  endfunction

  reg          init = 1'b1;
  reg [S-1:0]  gv = 0;                        // ghost: stage holds data (C2)
  wire [S-1:0] v = !rst_n ? {S{1'b0}} : gv;   // C9: rst_n acts at once
  wire         run = rst_n && init_n;
  wire         acc_n = accept_n && (no_pm == 0);             // C8

  // C2: which stages load at this edge, from the output backwards
  wire         gpush = v[S-1] && !acc_n;
  wire [S:0]   src = {v, launch};
  reg  [S-1:0] gen, glv;
  reg          l;
  integer      k;
  always @* begin
    l = gpush;
    for (k = S - 1; k >= 0; k = k - 1) begin
      glv[k] = l;                             // stage k's data leaves
      gen[k] = src[k] && (!v[k] || l);        // stage k loads
      l = gen[k];
    end
  end
  wire [S-1:0] gvn   = (v & ~glv) | gen;
  wire         gfull = (&v) && !gpush;        // C3
  reg  [2:0]   cnt;                           // C4
  always @* begin
    cnt = 0;
    for (k = 0; k < S; k = k + 1) cnt = cnt + v[k];
  end

  // C6/C7: one tracked launch, with its operands
  (* anyseq *) wire pick;
  reg               trk = 1'b0;
  reg [PW-1:0]      tpos = 0;                 // its stage
  reg [2:0]         ahead = 0;                // earlier launches not yet pushed
  reg [id_width-1:0] tid = 0;
  reg [a_width-1:0] ta = 0;
  reg [b_width-1:0] tb = 0;
  reg               tclr = 1'b0;
  reg [acc_width-1:0] texp = 0;               // acc after it accumulated (C5)
  reg [PW-1:0]      age = 0;
  reg               ns = 1'b0;                // accept_n read 0 every cycle since
  reg               idclr = 1'b0;             // C9: no id reached the output since rst_n
  reg               hold = 1'b0;              // C5: nothing could change acc at the last edge
  reg               wasinit = 1'b0;           // C9: init_n was low at the last edge
  reg [acc_width-1:0] pacc = 0;
  wire              take = run && launch && gen[0];
  wire              start = !trk && take && pick;
  // the tracked operation enters the accumulator at this edge
  wire              ent = (S == 1) ? start : (run && trk && tpos == S - 2 && gen[S-1]);
  wire [a_width-1:0] ea = (S == 1) ? a : ta;
  wire [b_width-1:0] eb = (S == 1) ? b : tb;
  wire              ec = (S == 1) ? clr_acc_n : tclr;

  always @(posedge clk) begin
    init <= 1'b0;
    pacc <= acc;
    hold <= run && !gen[S-1];
    wasinit <= rst_n && !init_n;
    if (!rst_n) idclr <= 1'b1;
    else if (gen[S-1]) idclr <= 1'b0;
    if (ent) texp <= (ec ? acc : {acc_width{1'b0}}) + prod(ea, eb);   // C5
    if (!run) begin                           // C9: both empty the pipeline
      gv <= 0; trk <= 1'b0;
    end else begin
      gv <= gvn;
      if (trk) begin
        ns <= ns && !acc_n;
        if (age != S - 1) age <= age + 1'b1;
        if (gpush) begin
          if (ahead == 0) trk <= 1'b0;        // the tracked operation was pushed
          else ahead <= ahead - 1'b1;
        end
        if (tpos != S - 1 && gen[tpos + 1]) tpos <= tpos + 1'b1;
      end else if (start) begin
        trk <= 1'b1; tpos <= 0; tid <= launch_id; age <= 0; ns <= 1'b1;
        ta <= a; tb <= b; tclr <= clr_acc_n;
        ahead <= cnt - gpush;
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    // C2-C4 (also while rst_n is low: the pipeline reads as empty)
    assert(arrive      == v[S-1]);                                   // C4
    assert(push_out_n  == !gpush);                                   // C2
    assert(pipe_census == cnt);                                      // C4
    assert(pipe_full   == gfull);                                    // C3
    assert(pipe_ovf    == (launch && gfull));                        // C3
    if (no_pm != 0) assert(!pipe_full && !pipe_ovf && push_out_n == !arrive); // C8
    if (!rst_n || idclr) assert(arrive_id == 0);                     // C9
    if (!rst_n) assert(acc == 0);                                    // C9 (asynchronous)
    if (!init && rst_n) begin
      if (wasinit) assert(acc == 0);                                 // C9 (init_n)
      else if (hold) assert(acc == pacc);                            // C5: acc holds
    end
    // C5/C6: the tracked operation
    if (trk && rst_n) begin
      assert(pipe_census > ahead);
      if (tpos == S - 1) assert(arrive && ahead == 0 && acc == texp);
      if (ahead == 0 && arrive) assert(tpos == S - 1 && arrive_id == tid);
      if (ns) assert(tpos == age);            // C7
    end
    // reachability (non-vacuity)
    cover(no_pm != 0 || (rst_n && pipe_full));                         // (C8: never with no_pm)
    cover(rst_n && pipe_census == S);
    cover(no_pm != 0 || (trk && tpos == S - 1 && !push_out_n && !ns)); // arrived after a stall
    cover(trk && tpos == S - 1 && tclr && pacc != 0 && acc != pacc);   // accumulated onto acc
    cover(trk && tpos == S - 1 && !tclr && $past(acc) != 0);           // cleared, then added
    cover(tc == 0 || (trk && tpos == S - 1 && ta[a_width-1] && !tb[b_width-1] && tb != 0)); // a negative product
    cover(trk && ahead == S - 1);
    cover(no_pm == 0 || (accept_n && !push_out_n));                    // C8: accept_n ignored
    cover(rst_n && !init_n && acc != 0);
    cover(rst_n && arrive && arrive_id != 0);
  end
endmodule
