// DW_ram_2r_2w_s_dff -- flip-flop register file, two synchronous write
// ports, two asynchronous read ports; 2^addr_width words.
//   en_w1_n / en_w2_n (active low): mem[addr_wN] <= data_wN on clk. When
//     both write the same address in one cycle, port 1's data is kept.
//   data_rN = mem[addr_rN] while en_rN_n = 0, else 0.
//   rst_n clears every word; rst_mode = 0 asynchronous, 1 synchronous.
module DW_ram_2r_2w_s_dff #(parameter width = 8, parameter addr_width = 3,
                            parameter rst_mode = 0) (
  input                   clk,
  input                   rst_n,
  input                   en_w1_n,
  input  [addr_width-1:0] addr_w1,
  input  [width-1:0]      data_w1,
  input                   en_w2_n,
  input  [addr_width-1:0] addr_w2,
  input  [width-1:0]      data_w2,
  input                   en_r1_n,
  input  [addr_width-1:0] addr_r1,
  output [width-1:0]      data_r1,
  input                   en_r2_n,
  input  [addr_width-1:0] addr_r2,
  output [width-1:0]      data_r2
);
  localparam integer D = 1 << addr_width;
  wire [D*width-1:0] mem;                    // word i at mem[i*width +: width]
  genvar i;
  generate
    for (i = 0; i < D; i = i + 1) begin : g_w
      // port 1 is tested first, so it wins a collision
      wire [width-1:0] d = (!en_w1_n && addr_w1 == i) ? data_w1 : data_w2;
      wire             we = (!en_w1_n && addr_w1 == i) || (!en_w2_n && addr_w2 == i);
      reg  [width-1:0] q;
      assign mem[i*width +: width] = q;
      if (rst_mode == 0) begin : g_arst
        always @(posedge clk or negedge rst_n)
          if (!rst_n)  q <= {width{1'b0}};
          else if (we) q <= d;
      end else begin : g_srst
        always @(posedge clk)
          if (!rst_n)  q <= {width{1'b0}};
          else if (we) q <= d;
      end
    end
  endgenerate
  assign data_r1 = en_r1_n ? {width{1'b0}} : mem[addr_r1*width +: width];
  assign data_r2 = en_r2_n ? {width{1'b0}} : mem[addr_r2*width +: width];
endmodule
