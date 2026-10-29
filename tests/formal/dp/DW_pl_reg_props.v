// Port-level properties of DW_pl_reg (flow/formal.py), from the
// contract in rtl/dw/DW_pl_reg.v's header, doc/families/dp.md
// (library-defined rows "DW_pl_reg" stages/enables, rst_mode,
// in_reg/out_reg) and doc/ip/DW_pl_reg.md, not from the implementation:
// the only state here is ghost state rebuilt from the ports.
//   C1 N = in_reg + stages - 1 + out_reg registers in a chain; N = 0 is a
//      wire (data_out = data_in)
//   C2 enable[i] loads register i (register 0 from data_in, register i from
//      register i - 1); a register whose enable is low holds, so data
//      behind it stalls while data ahead moves on; data_out is register
//      N - 1. One arbitrary word loaded into register 0 is tracked through
//      the chain under arbitrary enables: it is at the output exactly when
//      it has been loaded into register N - 1 and not yet replaced
//   C3 rst_mode 0: asynchronous (data_out = 0 while rst_n is low);
//      1: synchronous; rst_n active low clears every register to 0
//      whatever the enables
module DW_pl_reg_props #(parameter width = 8, parameter in_reg = 0, parameter stages = 4,
                         parameter out_reg = 0, parameter rst_mode = 0) (
  input clk, rst_n,
  input [stages-2+in_reg+out_reg:0] enable,
  input [width-1:0] data_in,
  input [width-1:0] data_out
);
  localparam integer N  = stages - 1 + in_reg + out_reg;  // C1
  localparam integer NZ = (N > 0) ? N : 1;
  localparam integer SW = $clog2(NZ + 1);

  reg          init = 1'b1;
  wire areset = (rst_mode == 0) && !rst_n;                // C3: asynchronous, active now

  reg          trk = 1'b0;                                // tracking a word (C2)
  reg [SW-1:0] s   = 0;                                   // the register holding it (front copy)
  reg [width-1:0] tw = 0;                                 // its value
  reg          bub = 1'b0;                                // it stalled while data ahead moved
  reg [NZ-1:0] z   = 0;                                   // register known to hold reset 0 (C3)
  (* anyseq *) wire pick;

  // data ahead of register s moves at this edge (a register beyond s + 1 loads)
  reg ahead;
  integer j;
  always @* begin
    ahead = 1'b0;
    for (j = 0; j < N; j = j + 1)
      if (j > s + 1 && enable[j]) ahead = 1'b1;
  end

  integer i;
  always @(posedge clk) begin
    init <= 1'b0;
    if (N > 0) begin
      if (!rst_n) begin                                   // C3: reset clears every register
        trk <= 1'b0; z <= {NZ{1'b1}};
      end else begin
        for (i = 0; i < N; i = i + 1)                     // C2: per-register loads
          if (enable[i]) z[i] <= (i == 0) ? 1'b0 : z[i-1];
        if (trk) begin
          if (s == N - 1) begin
            if (enable[s]) trk <= 1'b0;                   // replaced by the register behind
          end else if (enable[s+1]) begin
            s <= s + 1'b1;                                // moves on
          end else if (enable[s]) begin
            trk <= 1'b0;                                  // overwritten before it moved
          end else if (ahead) begin
            bub <= 1'b1;                                  // stalls while data ahead moves
          end
        end else if (pick && enable[0]) begin
          trk <= 1'b1; s <= 0; tw <= data_in; bub <= 1'b0;
        end
      end
    end
  end

  always @(posedge clk) begin
    if (N == 0) begin
      assert(data_out == data_in);                                  // C1 wire
      cover(data_out != 0);
    end else begin
      if (areset) assert(data_out == 0);                            // C3 asynchronous
      if (!areset) begin
        if (trk && s == N - 1) assert(data_out == tw);              // C2
        if (z[N-1]) assert(data_out == 0);                          // C3 clears every register
        if (!init && $past(rst_n) && !$past(enable[N-1]))
          assert(data_out == $past(data_out));                      // C2 last register holds
      end
      // reachability (non-vacuity)
      cover(!areset && trk && s == N - 1 && tw != 0);
      if (N >= 3) cover(!areset && trk && s == N - 1 && bub);       // stalled behind moving data
      cover(rst_n && $past(!rst_n) && $past(data_out) != 0 && $past(enable[N-1] == 0));
      if (N >= 2) cover(!areset && z[N-1] && $past(rst_n) && $past(enable[N-1]));   // a cleared register moves up
    end
  end
endmodule
