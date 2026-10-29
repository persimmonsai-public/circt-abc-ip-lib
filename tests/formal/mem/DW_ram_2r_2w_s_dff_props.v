// Port-level properties of DW_ram_2r_2w_s_dff (flow/formal.py). Derived
// from the contract in rtl/dw/DW_ram_2r_2w_s_dff.v's header,
// doc/families/mem.md (RAMs table) and doc/ip/DW_ram_2r_2w_s_dff.md, not from
// the implementation: the only state here is a ghost copy of one word at an
// arbitrary address A (2^addr_width words, so every address is in range).
//   W1 en_wN_n low: mem[addr_wN] <= data_wN on clk; no other word changes
//   W2 both ports write the same word in one cycle: port 1's data is kept
//   R1 data_rN = mem[addr_rN] while en_rN_n = 0 (combinational)
//   R2 data_rN = 0 while en_rN_n = 1
//   Z  rst_n clears every word; rst_mode 0 asynchronous (enabled reads give 0
//      while rst_n is low), 1 synchronous (cleared on the clk edge)
module DW_ram_2r_2w_s_dff_props #(parameter width = 8, parameter addr_width = 3,
                                  parameter rst_mode = 0) (
  input clk, rst_n,
  input en_w1_n, input [addr_width-1:0] addr_w1, input [width-1:0] data_w1,
  input en_w2_n, input [addr_width-1:0] addr_w2, input [width-1:0] data_w2,
  input en_r1_n, input [addr_width-1:0] addr_r1, input [width-1:0] data_r1,
  input en_r2_n, input [addr_width-1:0] addr_r2, input [width-1:0] data_r2
);
  (* anyconst *) wire [addr_width-1:0] A;    // the tracked address
  reg             init = 1'b1;
  reg [width-1:0] g = 0;                     // ghost mem[A]
  wire w1A = !en_w1_n && addr_w1 == A;
  wire w2A = !en_w2_n && addr_w2 == A;

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n)   g <= 0;                                    // Z
    else if (w1A) g <= data_w1;                              // W1, W2 (port 1 first)
    else if (w2A) g <= data_w2;                              // W1
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                                // start from reset
    if (en_r1_n) assert(data_r1 == 0);                       // R2
    if (en_r2_n) assert(data_r2 == 0);
    if (rst_mode == 0 && !rst_n) begin                       // Z (async: cleared at once)
      assert(data_r1 == 0);
      assert(data_r2 == 0);
    end else if (!init) begin                                // R1, W1, W2, Z
      if (!en_r1_n && addr_r1 == A) assert(data_r1 == g);
      if (!en_r2_n && addr_r2 == A) assert(data_r2 == g);
    end
    // reachability
    cover(!init && rst_n && w1A && w2A && data_w1 != data_w2 && g != data_w2);   // W2
    cover(!init && rst_n && !w1A && w2A && data_w2 != g);
    cover(!init && rst_n && A == {addr_width{1'b1}} && !en_r1_n && !en_r2_n &&
          addr_r1 == A && addr_r2 == A && data_r2 != 0);
    cover(!init && rst_n && en_r1_n && addr_r1 == A && g != 0);   // R2 hides a written word
    cover(!init && rst_n && en_r2_n && addr_r2 == A && g != 0);
    cover(!init && !rst_n && g != 0);                        // reset of a written word
  end
endmodule
