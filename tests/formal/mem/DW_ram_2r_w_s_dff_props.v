// Port-level properties of DW_ram_2r_w_s_dff (flow/formal.py). Derived
// from the contract in rtl/dw/DW_ram_2r_w_s_dff.v's header,
// doc/families/mem.md (RAMs table) and doc/ip/DW_ram_2r_w_s_dff.md, not from
// the implementation: the only state here is a ghost copy of one word at an
// arbitrary address A.
//   W1 mem[wr_addr] <= data_in on clk when cs_n and wr_n are both low; no
//      other word changes (A is arbitrary)
//   W2 a write to an address >= depth is dropped
//   R1 data_rd1_out = mem[rd1_addr], data_rd2_out = mem[rd2_addr],
//      combinational, independent of cs_n
//   R2 an address >= depth reads 0 (on either port)
//   Z  rst_n clears every word; rst_mode 0 asynchronous (data reads 0 while
//      rst_n is low), 1 synchronous (cleared on the clk edge)
module DW_ram_2r_w_s_dff_props #(parameter data_width = 8, parameter depth = 8,
                                 parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr, rd2_addr, wr_addr,
  input [data_width-1:0] data_in, data_rd1_out, data_rd2_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  (* anyconst *) wire [AW-1:0] A;            // the tracked address
  reg                  init = 1'b1;
  reg [data_width-1:0] g = 0;                // ghost mem[A]
  wire inA = A < depth;
  wire wrA = !cs_n && !wr_n && wr_addr == A;                 // W1

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) g <= 0;                                      // Z
    else if (wrA) g <= data_in;                              // W1
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                                // start from reset
    if (rd1_addr >= depth) assert(data_rd1_out == 0);        // R2
    if (rd2_addr >= depth) assert(data_rd2_out == 0);
    if (rst_mode == 0 && !rst_n) begin                       // Z (async: cleared at once)
      assert(data_rd1_out == 0);
      assert(data_rd2_out == 0);
    end else if (!init && inA) begin                         // R1, W1, W2, Z
      if (rd1_addr == A) assert(data_rd1_out == g);
      if (rd2_addr == A) assert(data_rd2_out == g);
    end
    // reachability
    cover(!init && rst_n && inA && A == depth - 1 && rd1_addr == A && rd2_addr == A && data_rd2_out != 0);
    cover(!init && rst_n && inA && rd2_addr == A && rd1_addr != A && data_rd2_out != data_rd1_out);
    cover(!init && rst_n && inA && rd1_addr == A && wrA && data_in != g);
    cover(!init && !rst_n && inA && g != 0);                 // reset of a written word
    if (depth < (1 << AW))
      cover(rst_n && !cs_n && !wr_n && wr_addr >= depth && rd1_addr >= depth && rd2_addr >= depth);
  end
endmodule
