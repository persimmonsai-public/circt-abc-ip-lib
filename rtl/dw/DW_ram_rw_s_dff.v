// DW_ram_rw_s_dff -- flip-flop RAM, one shared read/write address,
// synchronous write, asynchronous read.
//   cs_n, wr_n : active low; mem[rw_addr] <= data_in on clk when both are low.
//   rst_n      : clears every word; rst_mode = 0 asynchronous, 1 synchronous.
//   data_out   = mem[rw_addr] (combinational; also during a write it shows the
//                old word until the clock edge). An address >= depth reads 0
//                and is never written.
module DW_ram_rw_s_dff #(parameter data_width = 8, parameter depth = 8,
                         parameter rst_mode = 0) (
  input                               clk,
  input                               rst_n,
  input                               cs_n,
  input                               wr_n,
  input  [((depth > 1) ? $clog2(depth) : 1)-1:0] rw_addr,
  input  [data_width-1:0]             data_in,
  output [data_width-1:0]             data_out
);
  reg [data_width-1:0] mem [0:depth-1];
  wire we = !cs_n && !wr_n && rw_addr < depth;
  integer i;
  generate
    if (rst_mode == 0) begin : g_arst
      always @(posedge clk or negedge rst_n)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[rw_addr] <= data_in;
    end else begin : g_srst
      always @(posedge clk)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {data_width{1'b0}};
        else if (we)
          mem[rw_addr] <= data_in;
    end
  endgenerate
  assign data_out = (rw_addr < depth) ? mem[rw_addr] : {data_width{1'b0}};
endmodule
