// Port-level properties of DW_ram_r_w_s_dff (flow/formal.py). Derived
// from the contract in rtl/dw/DW_ram_r_w_s_dff.v's header, doc/families/mem.md
// (RAMs table) and doc/ip/DW_ram_r_w_s_dff.md, not from the implementation:
// the only state here is a ghost copy of one word at an arbitrary address A.
//   W1 a write happens on clk when cs_n and wr_n are both low:
//      mem[wr_addr] <= data_in; no other word changes (A is arbitrary)
//   W2 a write to an address >= depth is dropped (mem.md "all")
//   R1 data_out = mem[rd_addr], combinational, independent of cs_n
//   R2 an address >= depth reads 0 (mem.md "all")
//   Z  rst_n clears every word; rst_mode 0 asynchronous (data reads 0 while
//      rst_n is low), 1 synchronous (cleared on the clk edge)
module DW_ram_r_w_s_dff_props #(parameter data_width = 8, parameter depth = 8,
                                parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr, wr_addr,
  input [data_width-1:0] data_in, data_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  (* anyconst *) wire [AW-1:0] A;            // the tracked address
  reg                  init = 1'b1;
  reg [data_width-1:0] g = 0;                // ghost mem[A]
  wire inA  = A < depth;
  wire wrA  = !cs_n && !wr_n && wr_addr == A;                // W1

  always @(posedge clk) begin
    init <= 1'b0;
    if (!rst_n) g <= 0;                                      // Z
    else if (wrA) g <= data_in;                              // W1
  end

  always @(posedge clk) begin
    if (init) assume(!rst_n);                                // start from reset
    if (rd_addr >= depth) assert(data_out == 0);             // R2
    if (rst_mode == 0 && !rst_n) assert(data_out == 0);      // Z (async: cleared at once)
    else if (!init && inA && rd_addr == A) assert(data_out == g);   // R1, W1, W2, Z
    // reachability
    cover(!init && rst_n && inA && A == depth - 1 && rd_addr == A && data_out != 0);
    cover(!init && rst_n && inA && rd_addr == A && wrA && data_in != g);   // old word shown during the write
    cover(!init && !rst_n && inA && g != 0);                 // reset of a written word
    if (depth < (1 << AW))
      cover(rst_n && !cs_n && !wr_n && wr_addr >= depth && rd_addr >= depth);
  end
endmodule
