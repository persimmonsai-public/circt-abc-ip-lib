// Port-level properties of DW_lp_piped_fp_sum3 (flow/formal.py). Derived
// from the contract, not from the implementation: rtl/dw/DW_lp_piped_fp_sum3.v's
// header, the shared pipeline contract in the headers of rtl/dw/cip_lp_piped.v
// and rtl/dw/cip_lp_pipe.v, the DW_lp_pipe_mgr / DW_piped_mac / DW_lp_piped_*
// rows of doc/families/lp.md and doc/ip/DW_lp_piped_fp_sum3.md. The only state
// here is ghost state rebuilt from the ports.
//   P1 (DW_lp_pipe_mgr "stage movement") R = in_reg + (stages-1) + out_reg
//      stages; stage R-1 is the output, pushed when it holds data and
//      accept_n = 0. A stage loads when the stage before it (stage 0: an
//      accepted launch) holds data and it is empty or its own data leaves at
//      the same edge                                -> ghost valid bits gv
//   P2 ("pipe_full, pipe_ovf") combinational: pipe_full = a launch could not
//      be taken now; pipe_ovf = launch & pipe_full, and that launch is dropped
//   P3 ("arrive, arrive_id, pipe_census") arrive = the output stage holds
//      data; arrive_id = the launch_id it was launched with; push_out_n = 0
//      exactly when the output is pushed; pipe_census = stages holding data
//   P4 (no loss, order; follows from P1/P3) one arbitrary accepted launch is
//      tracked: it reaches the output after the launches ahead of it have
//      been pushed (none behind it overtakes it), carries its launch_id, and
//      is pushed exactly once (it then leaves the census); never earlier than
//      R cycles after its launch
//   P5 (bounded latency, from P1) while accept_n stays 0 (or no_pm = 1) from
//      its launch on, the tracked launch arrives exactly R cycles later
//   P6 (DW_lp_piped_* "function", header "z, status as DW_fp_sum3") when the
//      tracked launch arrives, {z, status} equal DW_fp_sum3 (same sig_width,
//      exp_width, ieee_compliance, arch_type) of the a, b, c, rnd present at its launch
//   P7 (DW_lp_piped_* "R = 0") combinational: arrive = launch, arrive_id =
//      launch_id, push_out_n = ~(launch & ~accept_n), pipe_full = accept_n,
//      pipe_ovf = launch & accept_n, pipe_census = 0, z/status of the
//      current operands
//   P8 (DW_lp_piped_fp_* "no_pm", DW_piped_mac "no_pm = 1") no_pm = 1:
//      accept_n is read as 0; the pipeline never stalls, pipe_full =
//      pipe_ovf = 0, push_out_n = ~arrive
//   P9 (DW_lp_piped_* "rst_mode") rst_n active low, 0 = asynchronous (the
//      pipeline is empty while rst_n = 0), 1 = synchronous; it empties the
//      pipeline. op_iso_mode is ignored (the same properties at any value); arch_type goes to DW_fp_sum3
module DW_lp_piped_fp_sum3_props #(
  parameter sig_width = 23, parameter exp_width = 8, parameter ieee_compliance = 0,
  parameter arch_type = 0, parameter op_iso_mode = 0, parameter id_width = 8,
  parameter in_reg = 0, parameter stages = 4, parameter out_reg = 0, parameter no_pm = 1,
  parameter rst_mode = 0) (
  input                          clk, rst_n,
  input  [sig_width+exp_width:0] a, b, c,
  input  [2:0]                   rnd,
  input  [sig_width+exp_width:0] z,
  input  [7:0]                   status,
  input                          launch,
  input  [id_width-1:0]          launch_id,
  input                          pipe_full, pipe_ovf, accept_n, arrive,
  input  [id_width-1:0]          arrive_id,
  input                          push_out_n,
  input  [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0]
                                 pipe_census
);
  localparam integer R  = in_reg + (stages - 1) + out_reg;
  localparam integer RR = (R > 0) ? R : 1;
  localparam integer CW = $clog2(((R > 1) ? R : 1) + 1);
  localparam integer F  = sig_width + exp_width + 1;
  localparam integer AW = $clog2(R + 2) + 1;

  // P6: the reference result of the operands present now
  wire [F-1:0] ez; wire [7:0] es;
  DW_fp_sum3 #(sig_width, exp_width, ieee_compliance, arch_type) u_ref (.a(a), .b(b), .c(c), .rnd(rnd), .z(ez), .status(es));

  reg init = 1'b1;
  wire acc_n  = accept_n && (no_pm == 0);          // P8
  wire areset = (rst_mode == 0) && !rst_n;         // P9: asynchronous reset active now

  // P1: ghost valid bits; gv is the state after the last edge, v what holds now
  reg  [RR-1:0] gv = 0;
  wire [RR-1:0] v = areset ? {RR{1'b0}} : gv;
  reg  [RR-1:0] src, ld, lv;                       // has data to give, loads, leaves
  reg  [CW-1:0] cnt;
  integer i;
  always @* begin
    src = {RR{1'b0}}; ld = {RR{1'b0}}; lv = {RR{1'b0}};
    src[0] = launch;
    for (i = 1; i < RR; i = i + 1) src[i] = v[i-1];
    lv[RR-1] = v[RR-1] && !acc_n;                  // the output is pushed
    for (i = RR - 1; i >= 0; i = i - 1) begin      // from the output backwards
      ld[i] = src[i] && (!v[i] || lv[i]);
      if (i > 0) lv[i-1] = ld[i];                  // stage i takes stage i-1's data
    end
    cnt = {CW{1'b0}};
    for (i = 0; i < RR; i = i + 1) cnt = cnt + v[i];
  end
  wire push_g = (R == 0) ? (launch && !acc_n) : lv[RR-1];
  wire take   = (R == 0) ? push_g : ld[0];         // the launch is accepted

  // P4/P5/P6: one tracked launch
  (* anyseq *) wire pick;
  reg          trk = 1'b0;
  reg [CW-1:0] ahead = 0;                          // launches ahead of it, still in the pipe
  reg [id_width-1:0] tid = 0;
  reg [F-1:0]  tz = 0;
  reg [7:0]    ts = 0;
  reg [AW-1:0] age = 0;                            // cycles since its launch (saturating)
  reg          nostall = 1'b0;                     // accept_n (as read) 0 since its launch
  wire at_out = trk && ahead == 0 && arrive;       // the tracked launch is the output now

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) begin                              // P9
      gv <= {RR{1'b0}}; trk <= 1'b0;
    end else begin
      if (R > 0) gv <= ld | (v & ~lv);             // P1
      if (trk) begin
        if (age != {AW{1'b1}}) age <= age + 1'b1;
        if (acc_n) nostall <= 1'b0;
        if (push_g) begin
          if (ahead == 0) trk <= 1'b0;             // pushed: it leaves
          else ahead <= ahead - 1'b1;
        end
      end else if (R > 0 && pick && take) begin
        trk <= 1'b1; ahead <= cnt - push_g; tid <= launch_id;
        tz <= ez; ts <= es; age <= 1; nostall <= !acc_n;
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                      // start from reset
    if (R == 0) begin                              // P7 (no state)
      assert(arrive == launch);
      assert(arrive_id == launch_id);
      assert(push_out_n == !(launch && !acc_n));
      assert(pipe_full == acc_n);
      assert(pipe_ovf == (launch && acc_n));
      assert(pipe_census == 0);
      if (launch) assert(z == ez && status == es); // P6 at R = 0
    end else begin
      if (areset) assert(!arrive && pipe_census == 0 && push_out_n && !pipe_full && !pipe_ovf); // P9
    end
    if (R > 0 && !init) begin
      assert(arrive == v[RR-1]);                   // P3
      assert(push_out_n == !push_g);               // P3
      assert(pipe_census == cnt);                  // P3
      assert(pipe_full == !(!v[0] || lv[0]));      // P2
      assert(pipe_ovf == (launch && pipe_full));   // P2
      // (an asynchronous reset discards the tracked launch: P9)
      if (trk && !areset) assert(ahead < cnt);     // P4: it is still in the pipe
      if (at_out) begin                            // P4, P6
        assert(arrive_id == tid);
        assert(z == tz && status == ts);
        assert(age >= R);                          // P4: not earlier than R cycles
      end
      if (trk && nostall && !areset) begin         // P5
        assert(age <= R);
        if (age == R) assert(at_out);
      end
    end
    if (no_pm != 0) begin                          // P8
      assert(!pipe_full && !pipe_ovf);
      if (!init) assert(push_out_n == !arrive);
    end

    // reachability (non-vacuity)
    if (R == 0) begin
      cover(launch && !push_out_n && status != 0);
      if (no_pm == 0) cover(launch && accept_n && pipe_ovf);
      if (no_pm != 0) cover(launch && accept_n && !push_out_n);
    end else begin
      cover(rst_n && at_out && !push_out_n && status != 0);
      cover(rst_n && pipe_census == R && arrive);
      cover(rst_n && at_out && age == R && $past(rst_n));
      cover(!rst_n && $past(rst_n) && $past(pipe_census) != 0); // reset of a non-empty pipe
      if (no_pm == 0) begin
        cover(rst_n && pipe_full);
        cover(rst_n && pipe_ovf);
        cover(rst_n && at_out && !nostall && !push_out_n);   // stalled, then pushed
        cover(rst_n && at_out && age > R + 1);
        if (R > 1) cover(rst_n && $past(rst_n && arrive && accept_n) && arrive
                         && pipe_census > $past(pipe_census) && $past(pipe_census) < R); // a bubble collapses
      end else begin
        cover(rst_n && accept_n && arrive && !push_out_n);  // P8: pushed although accept_n = 1
      end
    end
  end
endmodule
