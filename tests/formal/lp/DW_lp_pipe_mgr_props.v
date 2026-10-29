// Port-level properties of DW_lp_pipe_mgr (flow/formal.py). Derived
// from the contract in rtl/dw/DW_lp_pipe_mgr.v's and rtl/dw/cip_lp_pipe.v's
// headers, the DW_lp_pipe_mgr rows of doc/families/lp.md ("stage movement",
// "pipe_full, pipe_ovf", "arrive, arrive_id, pipe_census", "rst_n, init_n")
// and doc/ip/DW_lp_pipe_mgr.md, not from the implementation: the only state
// here is ghost state rebuilt from the ports.
//   C1 (stage movement) stage stages-1 is the output; it is pushed
//      (push_out_n = 0) when it holds data and accept_n = 0. A stage loads
//      when the stage before it (stage 0: launch) holds data and it is empty
//      or its own data leaves at the same edge   -> ghost valid bit per stage
//   C2 (stage movement) pipe_en_bus[i] = 1 exactly when stage i loads; an
//      empty stage (empty source) is never enabled
//   C3 (pipe_full, pipe_ovf) combinational: pipe_full = every stage holds
//      data and the output is not pushed; pipe_ovf = launch & pipe_full, and
//      that launch is dropped
//   C4 (arrive, arrive_id, pipe_census) arrive = the output stage holds
//      data; arrive_id = the launch_id it was launched with; pipe_census =
//      number of stages holding data
//   C5 (no loss, order) an accepted launch is never lost, arrives exactly
//      once with its launch_id, and only after every earlier launch has
//      been pushed (one arbitrary accepted launch is tracked)
//   C6 (latency, from C1) while accept_n stays 0 nothing stalls: a launch
//      reaches the output stage stages - 1 cycles after it enters stage 0
//   C7 (rst_n, init_n) rst_n asynchronous, init_n synchronous, both active
//      low; both empty the pipeline; the ids are cleared by rst_n only
//      (arrive_id = 0 while rst_n is low and after it until an id reaches
//      the output stage)
module DW_lp_pipe_mgr_props #(parameter stages = 2, parameter id_width = 2) (
  input                          clk, rst_n, init_n, launch,
  input  [id_width-1:0]          launch_id,
  input                          pipe_full, pipe_ovf,
  input  [stages-1:0]            pipe_en_bus,
  input                          accept_n, arrive,
  input  [id_width-1:0]          arrive_id,
  input                          push_out_n,
  input  [$clog2(stages+1)-1:0]  pipe_census
);
  localparam integer S  = stages;
  localparam integer CW = $clog2(S + 1);
  localparam integer PW = (S > 1) ? $clog2(S) : 1;          // stage index

  reg          init = 1'b1;
  reg [S-1:0]  gv = 0;                        // ghost: stage holds data (C1)
  wire [S-1:0] v = !rst_n ? {S{1'b0}} : gv;   // C7: rst_n acts at once
  wire         run = rst_n && init_n;

  // C1: which stages load at this edge, from the output backwards
  wire         gpush = v[S-1] && !accept_n;
  wire [S:0]   src = {v, launch};             // src[i]: what stage i loads from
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
  reg  [CW-1:0] cnt;                          // C4
  always @* begin
    cnt = 0;
    for (k = 0; k < S; k = k + 1) cnt = cnt + v[k];
  end

  // C5/C6: one tracked launch
  (* anyseq *) wire pick;
  reg               trk = 1'b0;
  reg [PW-1:0]      tpos = 0;                 // its stage
  reg [CW-1:0]      ahead = 0;                // earlier launches not yet pushed
  reg [id_width-1:0] tid = 0;
  reg [PW-1:0]      age = 0;                  // cycles since it entered stage 0
  reg               ns = 1'b0;                // accept_n = 0 every cycle since
  reg               idclr = 1'b0;             // C7: no id reached the output since rst_n
  wire              take = run && launch && gen[0];   // an accepted launch

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) idclr <= 1'b1;
    else if (gen[S-1]) idclr <= 1'b0;         // an id was loaded into the output stage
    if (!run) begin                           // C7: both empty the pipeline
      gv <= 0; trk <= 1'b0;
    end else begin
      gv <= gvn;
      if (trk) begin
        ns <= ns && !accept_n;
        if (age != S - 1) age <= age + 1'b1;
        if (gpush) begin
          if (ahead == 0) trk <= 1'b0;        // the tracked launch was pushed
          else ahead <= ahead - 1'b1;
        end
        if (tpos != S - 1 && gen[tpos + 1]) tpos <= tpos + 1'b1;
      end else if (take && pick) begin
        trk <= 1'b1; tpos <= 0; tid <= launch_id; age <= 0; ns <= 1'b1;
        ahead <= cnt - gpush;                 // what stays in the pipe ahead of it
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    // C1, C3, C4 (also while rst_n is low: the pipeline reads as empty)
    assert(arrive      == v[S-1]);                                   // C4
    assert(push_out_n  == !gpush);                                   // C1
    assert(pipe_census == cnt);                                      // C4
    assert(pipe_full   == gfull);                                    // C3
    assert(pipe_ovf    == (launch && gfull));                        // C3
    // C2: never for an empty source, in every cycle
    assert(!pipe_en_bus[0] || launch);
    for (k = 1; k < S; k = k + 1) assert(!pipe_en_bus[k] || v[k-1]);
    if (run) assert(pipe_en_bus == gen);                             // C2
    // C7: ids cleared by rst_n
    if (!rst_n || idclr) assert(arrive_id == 0);
    // C5: the tracked launch arrives with its id, after every earlier one
    if (trk && rst_n) begin                  // (rst_n low: being emptied, C7)
      assert(pipe_census > ahead);            // still inside, behind `ahead` others
      if (tpos == S - 1) assert(arrive && ahead == 0);
      if (ahead == 0 && arrive) assert(tpos == S - 1 && arrive_id == tid);
      if (ns) assert(tpos == age);            // C6
    end
    // reachability (non-vacuity)
    cover(rst_n && pipe_full);
    cover(rst_n && init_n && pipe_ovf);
    cover(rst_n && pipe_census == S);
    cover(trk && tpos == S - 1 && !push_out_n && !ns);  // arrived after a stall
    cover(trk && tpos == S - 1 && !push_out_n && ns);   // arrived with no stall
    cover(trk && ahead == S - 1);
    cover(S == 1 || (run && arrive && accept_n && pipe_en_bus[0])); // bubble collapsing
    cover(rst_n && !init_n && pipe_census == S);        // init_n empties a full pipe
    cover(!rst_n && $past(rst_n) && $past(pipe_census) != 0);
    cover(rst_n && arrive && arrive_id != 0);
  end
endmodule
