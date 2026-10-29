// Port-level properties of DW_lp_piped_prod_sum (flow/formal.py), a managed pipelined sum of products.
// Derived from the contract in rtl/dw/DW_lp_piped_prod_sum.v's header, rtl/dw/cip_lp_piped.v's
// and rtl/dw/cip_lp_pipe.v's headers (the shared pipeline behaviour), the
// DW_lp_piped_* and DW_lp_pipe_mgr rows of doc/families/lp.md and
// doc/ip/DW_lp_piped_prod_sum.md, not from the implementation: the only state here is
// ghost state rebuilt from the ports.
//   C1 (function) sum as DW02_prod_sum: the num_inputs products a_i * b_i (two's
//      complement when tc_mode = 1, sign-extended), added mod 2^sum_width
//      Source: rtl/dw/DW_lp_piped_prod_sum.v header, the DW_lp_piped_* "function"
//      row and doc/ip/DW02_prod_sum.md
//   C2 (pipeline) R = in_reg + (stages - 1) + out_reg registers managed as
//      DW_lp_pipe_mgr with R stages (no init_n): stage R-1 is the output,
//      pushed (push_out_n = 0) when it holds data and accept_n = 0; a stage
//      loads when the stage before it (stage 0: launch) holds data and it is
//      empty or its own data leaves at the same edge  -> ghost valid bits
//   C3 (DW_lp_pipe_mgr pipe_full, pipe_ovf) combinational: pipe_full = every
//      stage holds data and the output is not pushed; pipe_ovf = launch &
//      pipe_full (that launch is dropped)
//   C4 (DW_lp_pipe_mgr arrive, arrive_id, pipe_census) arrive = the output
//      stage holds data, arrive_id = its launch_id, pipe_census = number of
//      stages holding data (CW bits)
//   C5 (no loss, order, data) an accepted launch is never lost, arrives
//      exactly once, after every earlier launch has been pushed, with its
//      launch_id and with the C1 result of the operands it was launched with
//      (the result outputs are defined only while arrive = 1). One arbitrary
//      accepted launch is tracked
//   C6 (latency, from C2) while accept_n stays 0 nothing stalls: a launch
//      reaches the output stage R - 1 cycles after it enters stage 0
//   C7 (R = 0) combinational: arrive = launch, arrive_id = launch_id,
//      push_out_n = ~(launch & ~accept_n), pipe_full = accept_n, pipe_ovf =
//      launch & accept_n, pipe_census = 0, the result is C1 of the inputs
//   C8 (rst_mode) 0: asynchronous, 1: synchronous rst_n, active low; it
//      empties the pipeline and clears the ids (DW_lp_pipe_mgr rst_n row):
//      arrive_id = 0 after it until an id reaches the output stage
//   op_iso_mode is accepted and ignored (the same properties for any value)
module DW_lp_piped_prod_sum_props #(parameter a_width = 8, parameter b_width = 8, parameter num_inputs = 2,
                                    parameter sum_width = 17, parameter id_width = 8, parameter in_reg = 0,
                                    parameter stages = 2, parameter out_reg = 0, parameter tc_mode = 0,
                                    parameter rst_mode = 0, parameter op_iso_mode = 0) (
  input                  clk, rst_n,
  input  [a_width*num_inputs-1:0] a,
  input  [b_width*num_inputs-1:0] b,
  input  [sum_width-1:0]        sum,
  input  [id_width-1:0]         launch_id,
  input                         launch, pipe_full, pipe_ovf, accept_n, arrive,
  input  [id_width-1:0]         arrive_id,
  input                         push_out_n,
  input  [$clog2(((in_reg+stages-1+out_reg > 1) ? in_reg+stages-1+out_reg : 1)+1)-1:0] pipe_census
);
  localparam integer R  = in_reg + (stages - 1) + out_reg;
  localparam integer S  = (R > 0) ? R : 1;                  // ghost size
  localparam integer CW = $clog2(((R > 1) ? R : 1) + 1);
  localparam integer PW = (S > 1) ? $clog2(S) : 1;          // stage index

  // C1 ghost operation: every word extended to XW >= sum_width bits, the
  // products and their sum taken mod 2^XW, then cut to sum_width
  localparam integer RW = sum_width;
  localparam integer XW = (sum_width > a_width + b_width) ? sum_width : a_width + b_width;
  reg  [XW-1:0] tot, ea, eb;
  integer       i;
  always @* begin
    tot = 0;
    for (i = 0; i < num_inputs; i = i + 1) begin
      ea = (tc_mode != 0) ? {{XW{a[i*a_width + a_width - 1]}}, a[i*a_width +: a_width]}
                          : {{XW{1'b0}}, a[i*a_width +: a_width]};
      eb = (tc_mode != 0) ? {{XW{b[i*b_width + b_width - 1]}}, b[i*b_width +: b_width]}
                          : {{XW{1'b0}}, b[i*b_width +: b_width]};
      tot = tot + ea * eb;
    end
  end
  wire [RW-1:0] fres = tot[RW-1:0];
  wire [RW-1:0] res  = sum;
  reg          init = 1'b1;
  wire         arst = (rst_mode == 0) && !rst_n;            // C8: acts at once
  reg [S-1:0]  gv = 0;                        // ghost: stage holds data (C2)
  wire [S-1:0] v = arst ? {S{1'b0}} : gv;

  // C2: which stages load at this edge, from the output backwards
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
  reg [RW-1:0]      tres = 0;                 // its C1 result
  reg [PW-1:0]      age = 0;                  // cycles since it entered stage 0
  reg               ns = 1'b0;                // accept_n = 0 every cycle since
  reg               idclr = 1'b0;             // C8: no id reached the output since rst_n
  wire              take = rst_n && launch && gen[0];   // an accepted launch

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) idclr <= 1'b1;
    else if (gen[S-1]) idclr <= 1'b0;
    if (!rst_n) begin                         // C8: empties the pipeline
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
        trk <= 1'b1; tpos <= 0; tid <= launch_id; tres <= fres; age <= 0; ns <= 1'b1;
        ahead <= cnt - gpush;                 // what stays in the pipe ahead of it
      end
    end
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                 // start from reset
    if (R == 0) begin                         // C7
      assert(arrive      == launch);
      assert(arrive_id   == launch_id);
      assert(push_out_n  == !(launch && !accept_n));
      assert(pipe_full   == accept_n);
      assert(pipe_ovf    == (launch && accept_n));
      assert(pipe_census == 0);
      if (launch) assert(res == fres);        // C1
      cover(launch && !accept_n);
      cover(pipe_ovf);
    end else if (!init || rst_mode == 0) begin  // (sync reset: registers settle at the first edge)
      // C2-C4 (also while an asynchronous rst_n is low: the pipe reads as empty)
      assert(arrive      == v[S-1]);                                 // C4
      assert(push_out_n  == !gpush);                                 // C2
      assert(pipe_census == cnt);                                    // C4
      assert(pipe_full   == gfull);                                  // C3
      assert(pipe_ovf    == (launch && gfull));                      // C3
      if (arst || idclr) assert(arrive_id == 0);                     // C8
      // C5: the tracked launch arrives with its id and result, after every earlier one
      if (trk && !arst) begin
        assert(pipe_census > ahead);          // still inside, behind `ahead` others
        if (tpos == S - 1) assert(arrive && ahead == 0);
        if (ahead == 0 && arrive) assert(tpos == S - 1 && arrive_id == tid && res == tres);
        if (ns) assert(tpos == age);          // C6
      end
      // reachability (non-vacuity)
      cover(rst_n && pipe_full);
      cover(rst_n && pipe_ovf);
      cover(rst_n && pipe_census == R);
      cover(trk && tpos == S - 1 && !push_out_n && !ns);  // arrived after a stall
      cover(trk && tpos == S - 1 && !push_out_n && ns);   // arrived with no stall
      cover(trk && ahead == S - 1);
      cover(R == 1 || (rst_n && arrive && accept_n && launch && !pipe_full)); // bubble collapsing
      cover(!rst_n && $past(rst_n) && $past(pipe_census) != 0);
      cover(rst_n && arrive && arrive_id != 0);
    end
    cover(trk && ahead == 0 && arrive && sum[RW-1]);
    cover(arrive && rst_n && sum != 0);
  end
endmodule
