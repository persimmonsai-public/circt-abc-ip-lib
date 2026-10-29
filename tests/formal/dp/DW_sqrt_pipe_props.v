// Port-level properties of DW_sqrt_pipe (flow/formal.py), from the
// contract in rtl/dw/DW_sqrt_pipe.v's header, doc/families/dp.md
// (library-defined rows "DW_sqrt_seq, DW_sqrt_pipe" tc_mode, "_pipe"
// latency/stall, rst_mode, op_iso_mode) and doc/ip/DW_sqrt_pipe.md, not
// from the implementation: the only state here is ghost state rebuilt from
// the ports.
//   C1 root = floor(sqrt(a)): the largest r with r*r <= a; tc_mode = 1
//      takes the root of |a| for a two's complement a
//   C2 latency: the root of the operand applied at an advancing edge is at
//      the output after num_stages - 1 advancing edges, exactly
//   C3 stall_mode = 0: advance every cycle; 1: all stages advance when
//      en = 1 and hold when en = 0
//   C4 rst_mode 0: no reset; 1: asynchronous (root = 0 while rst_n is low);
//      2: synchronous; reset clears the whole output pipeline to 0
//   C5 num_stages = 1 is combinational; op_iso_mode is ignored
module DW_sqrt_pipe_props #(parameter width = 2, parameter tc_mode = 0,
                            parameter num_stages = 2, parameter stall_mode = 1,
                            parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en,
  input [width-1:0] a,
  input [(width+1)/2-1:0] root
);
  localparam integer R  = (width + 1) / 2;
  localparam integer D  = num_stages - 1;
  localparam integer CW = $clog2(num_stages + 1);

  // C1: the reference root of the current operand, as the largest k with
  // k*k <= |a| (k*k is a constant for each candidate)
  wire [width-1:0] ua = (tc_mode != 0 && a[width-1]) ? -a : a;
  reg  [R-1:0]     ref;
  integer k;
  always @* begin
    ref = 0;
    for (k = 1; k < (1 << R); k = k + 1)
      if (k * k <= ua) ref = k;
  end

  reg          init = 1'b1;
  wire adv    = (stall_mode == 0) || en;                  // C3
  wire rstc   = (rst_mode != 0) && !rst_n;                // C4: reset at this edge
  wire areset = (rst_mode == 1) && !rst_n;                // C4: asynchronous, active now

  reg          trk = 1'b0;                                // tracking an operand (C2)
  reg [CW-1:0] pos = 0;                                   // advancing edges still to go
  reg [R-1:0]  tw  = 0;                                   // its root
  reg          clr = 1'b0;                                // a reset has happened (C4)
  reg [CW-1:0] fill = 0;                                  // advancing edges since then
  (* anyseq *) wire pick;

  always @(posedge clk) begin
    init <= 1'b0;
    if (rstc) begin
      trk <= 1'b0; clr <= 1'b1; fill <= 0;
    end else if (adv) begin
      if (fill < D) fill <= fill + 1'b1;
      if (trk) begin
        if (pos == 0) trk <= 1'b0; else pos <= pos - 1'b1;
      end
      if (pick && (!trk || pos == 0)) begin
        trk <= 1'b1; pos <= D - 1; tw <= ref;
      end
    end
  end

  always @(posedge clk) begin
    if (D == 0) begin
      assert(root == ref);                                          // C1, C5
    end else begin
      if (areset) assert(root == 0);                                // C4 asynchronous
      if (!areset) begin
        if (trk && pos == 0) assert(root == tw);                    // C1, C2
        if (clr && fill < D) assert(root == 0);                     // C4 clears every stage
        if (!init && stall_mode != 0 && !$past(en) && !$past(rstc))
          assert(root == $past(root));                              // C3 hold
      end
    end
    // reachability (non-vacuity)
    if (D > 0) begin
      cover(!areset && trk && pos == 0 && root[R-1]);
      if (stall_mode != 0)
        cover(!areset && trk && pos == 0 && !$past(adv) && $past(trk)); // arrives after a stall
      if (rst_mode != 0)
        cover(clr && rst_n && fill == D && $past(fill) == D - 1 && $past(rst_n)); // last cleared stage leaves
      cover(rst_n && !$past(rst_n) && $past(root) != 0);                  // reset of a non-zero output
    end else begin
      cover(root[R-1]);
    end
    if (tc_mode != 0) cover(a[width-1] && root != 0);
  end
endmodule
