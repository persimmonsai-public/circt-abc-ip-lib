// DW_ram_2r_w_a_dff -- flip-flop RAM with an asynchronous (strobed) write
// port, two read addresses and a write address, asynchronous read.
//   Write clock: the rising edge of wr_n (the end of the write strobe) while
//     cs_n is low writes data_in to mem[wr_addr];
//     cs_n, wr_addr and data_in must be stable around that edge.
//   test_mode = 1 (scan): the write clock is test_clk instead; a write
//     happens on its rising edge while cs_n and wr_n are both low.
//   rst_n: clears every word; rst_mode = 0 asynchronous, 1 synchronous to
//     the write clock.
//   data_rd1_out = mem[rd1_addr],
//   data_rd2_out = mem[rd2_addr]; an address >= depth reads 0 and is never
//   written.
module DW_ram_2r_w_a_dff #(parameter data_width = 8, parameter depth = 8,
                          parameter rst_mode = 0) (
  input                               rst_n,
  input                               cs_n,
  input                               wr_n,
  input                               test_mode,
  input                               test_clk,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] rd2_addr,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  input  [data_width-1:0]             data_in,
  output [data_width-1:0]             data_rd1_out,
  output [data_width-1:0]             data_rd2_out
);
  reg [data_width-1:0] mem [0:depth-1];
  wire wclk = test_mode ? test_clk : wr_n;
  wire we   = !cs_n && (!test_mode || !wr_n) && wr_addr < depth;
  integer i;
  generate
    if (rst_mode == 0) begin : g_arst
      always @(posedge wclk or negedge rst_n)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[wr_addr] <= data_in;
    end else begin : g_srst
      always @(posedge wclk)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[wr_addr] <= data_in;
    end
  endgenerate
  assign data_rd1_out = (rd1_addr < depth) ? mem[rd1_addr] : {data_width{1'b0}};
  assign data_rd2_out = (rd2_addr < depth) ? mem[rd2_addr] : {data_width{1'b0}};
endmodule
