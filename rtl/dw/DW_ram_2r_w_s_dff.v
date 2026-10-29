// DW_ram_2r_w_s_dff -- flip-flop register file, one synchronous write port,
// two asynchronous read ports.
//   cs_n, wr_n : active low; mem[wr_addr] <= data_in on clk when both are low.
//   rst_n      : clears every word; rst_mode = 0 asynchronous, 1 synchronous.
//   data_rd1_out = mem[rd1_addr], data_rd2_out = mem[rd2_addr]; an address
//   >= depth reads 0, a write to one is dropped.
module DW_ram_2r_w_s_dff #(parameter data_width = 8, parameter depth = 8,
                           parameter rst_mode = 0) (
  input                               clk,
  input                               rst_n,
  input                               cs_n,
  input                               wr_n,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] rd1_addr,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] rd2_addr,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  input  [data_width-1:0]             data_in,
  output [data_width-1:0]             data_rd1_out,
  output [data_width-1:0]             data_rd2_out
);
  reg [data_width-1:0] mem [0:depth-1];
  wire we = !cs_n && !wr_n && wr_addr < depth;
  integer i;
  generate
    if (rst_mode == 0) begin : g_arst
      always @(posedge clk or negedge rst_n)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[wr_addr] <= data_in;
    end else begin : g_srst
      always @(posedge clk)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[wr_addr] <= data_in;
    end
  endgenerate
  assign data_rd1_out = (rd1_addr < depth) ? mem[rd1_addr] : {data_width{1'b0}};
  assign data_rd2_out = (rd2_addr < depth) ? mem[rd2_addr] : {data_width{1'b0}};
endmodule
