// Port-level properties of DW_prod_sum_pipe (flow/formal.py), from the
// contract in rtl/dw/DW_prod_sum_pipe.v's header, doc/families/dp.md
// (library-defined rows "DW02_prod_sum, DW_prod_sum_pipe" extension, "_pipe"
// latency/stall, rst_mode, op_iso_mode) and doc/ip/DW_prod_sum_pipe.md, not
// from the implementation: the only state here is ghost state rebuilt from
// the ports.
//   C1 sum = sum over i of a_i * b_i, a_i = a[i*a_width +: a_width],
//      b_i = b[i*b_width +: b_width]; tc = 1: every word two's complement
//      (each product sign-extended), tc = 0 unsigned; mod 2^sum_width
//   C2 latency: the sum of the operands applied at an advancing edge is at
//      the output after num_stages - 1 advancing edges, exactly
//   C3 stall_mode = 0: advance every cycle; 1: all stages advance when
//      en = 1 and hold when en = 0
//   C4 rst_mode 0: no reset; 1: asynchronous (sum = 0 while rst_n is low);
//      2: synchronous; reset clears the whole output pipeline to 0
//   C5 num_stages = 1 is combinational; op_iso_mode is ignored
module DW_prod_sum_pipe_props #(parameter a_width = 2, parameter b_width = 2,
                                parameter num_inputs = 2, parameter sum_width = 4,
                                parameter num_stages = 2, parameter stall_mode = 1,
                                parameter rst_mode = 1, parameter op_iso_mode = 0) (
  input clk, rst_n, en, tc,
  input [a_width*num_inputs-1:0] a, input [b_width*num_inputs-1:0] b,
  input [sum_width-1:0] sum
);
  localparam integer P  = a_width + b_width;
  localparam integer XW = (sum_width > P) ? sum_width : P;   // exact products, then mod 2^sum_width
  localparam integer D  = num_stages - 1;
  localparam integer CW = $clog2(num_stages + 1);

  // C1: the reference sum of the current operands
  wire [num_inputs*XW-1:0] terms;
  genvar g;
  generate
    for (g = 0; g < num_inputs; g = g + 1) begin : g_t
      wire signed [XW-1:0] p_s = $signed(a[g*a_width +: a_width]) * $signed(b[g*b_width +: b_width]);
      wire        [XW-1:0] p_u = a[g*a_width +: a_width] * b[g*b_width +: b_width];
      assign terms[g*XW +: XW] = tc ? p_s : p_u;
    end
  endgenerate
  reg [XW-1:0] acc;
  integer i;
  always @* begin
    acc = 0;
    for (i = 0; i < num_inputs; i = i + 1) acc = acc + terms[i*XW +: XW];
  end
  wire [sum_width-1:0] ref = acc[sum_width-1:0];

  reg          init = 1'b1;
  wire adv    = (stall_mode == 0) || en;                  // C3
  wire rstc   = (rst_mode != 0) && !rst_n;                // C4: reset at this edge
  wire areset = (rst_mode == 1) && !rst_n;                // C4: asynchronous, active now

  reg          trk = 1'b0;                                // tracking an operand set (C2)
  reg [CW-1:0] pos = 0;                                   // advancing edges still to go
  reg [sum_width-1:0] tw = 0;                             // its sum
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
      assert(sum == ref);                                           // C1, C5
    end else begin
      if (areset) assert(sum == 0);                                 // C4 asynchronous
      if (!areset) begin
        if (trk && pos == 0) assert(sum == tw);                     // C1, C2
        if (clr && fill < D) assert(sum == 0);                      // C4 clears every stage
        if (!init && stall_mode != 0 && !$past(en) && !$past(rstc))
          assert(sum == $past(sum));                                // C3 hold
      end
    end
    // reachability (non-vacuity)
    if (D > 0) begin
      cover(!areset && trk && pos == 0 && sum[sum_width-1] && tc);
      if (stall_mode != 0)
        cover(!areset && trk && pos == 0 && !$past(adv) && $past(trk)); // arrives after a stall
      if (rst_mode != 0)
        cover(clr && rst_n && fill == D && $past(fill) == D - 1 && $past(rst_n)); // last cleared stage leaves
      cover(rst_n && !$past(rst_n) && $past(sum) != 0);                   // reset of a non-zero output
    end else begin
      cover(sum[sum_width-1] && tc);
    end
  end
endmodule
