// Reference models for the sequential blocks, compared cycle by cycle with
// the implementation by random simulation (spec_job in flow/job.py). Written for
// clarity, not area: the FIFO is a shift-register queue rather than a
// circular buffer, the Gray counter counts in binary and converts.

module DW03_updn_ctr_ref #(parameter width = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset,
  output reg [width-1:0] count, output tercnt);
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)    count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= (up_dn == 1'b1) ? count + 1 : count - 1;
  assign tercnt = (up_dn == 1'b1) ? (count == {width{1'b1}}) : (count == 0);
endmodule

module DW03_bictr_scnto_ref #(parameter width = 8, parameter count_to = 8) (
  input [width-1:0] data, input up_dn, load, cen, clk, reset,
  output reg [width-1:0] count, output tercnt);
  always @(posedge clk or negedge reset)
    if (reset == 1'b0)    count <= 0;
    else if (load == 1'b0) count <= data;
    else if (cen == 1'b1)  count <= (up_dn == 1'b1) ? count + 1 : count - 1;
  assign tercnt = (count == count_to % (1 << width));
endmodule

module DW_cntr_gray_ref #(parameter width = 8) (
  input clk, rst_n, init_n, load_n, input [width-1:0] data, input cen,
  output [width-1:0] count);
  reg [width-1:0] bin;
  reg [width-1:0] dbin;
  integer i;
  always @* begin                           // Gray -> binary of `data`
    dbin[width-1] = data[width-1];
    for (i = width - 2; i >= 0; i = i - 1) dbin[i] = dbin[i+1] ^ data[i];
  end
  always @(posedge clk or negedge rst_n)
    if (!rst_n)       bin <= 0;
    else if (!init_n) bin <= 0;
    else if (!load_n) bin <= dbin;
    else if (cen)     bin <= bin + 1;
  assign count = bin ^ (bin >> 1);
endmodule

module DW_ram_r_w_s_dff_ref #(parameter data_width = 8, parameter depth = 8,
                              parameter rst_mode = 0) (
  input clk, rst_n, cs_n, wr_n,
  input [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr, wr_addr,
  input [data_width-1:0] data_in, output [data_width-1:0] data_out);
  reg [data_width-1:0] mem [0:depth-1];
  integer i;
  generate if (rst_mode == 0) begin : g_a
    always @(posedge clk or negedge rst_n)
      if (!rst_n) for (i = 0; i < depth; i = i + 1) mem[i] <= 0;
      else for (i = 0; i < depth; i = i + 1)
        if (!cs_n && !wr_n && wr_addr == i) mem[i] <= data_in;
  end else begin : g_s
    always @(posedge clk)
      if (!rst_n) for (i = 0; i < depth; i = i + 1) mem[i] <= 0;
      else for (i = 0; i < depth; i = i + 1)
        if (!cs_n && !wr_n && wr_addr == i) mem[i] <= data_in;
  end endgenerate
  reg [data_width-1:0] rd;
  always @* begin
    rd = 0;
    for (i = 0; i < depth; i = i + 1) if (rd_addr == i) rd = mem[i];
  end
  assign data_out = rd;
endmodule

// Queue model: q[0] is the head; a pop shifts everything down one place.
module DW_fifo_s1_sf_ref #(parameter width = 8, parameter depth = 4,
                           parameter ae_level = 1, parameter af_level = 1,
                           parameter err_mode = 0, parameter rst_mode = 0) (
  input clk, rst_n, push_req_n, pop_req_n, diag_n, input [width-1:0] data_in,
  output empty, almost_empty, half_full, almost_full, full, error,
  output [width-1:0] data_out);
  reg [width-1:0] q [0:depth-1];
  integer n, i;
  reg err;
  reg do_push, do_pop, bad;
  task step;
    begin
      do_pop  = !pop_req_n && n > 0;
      do_push = !push_req_n && (n < depth || do_pop);
      bad     = (!push_req_n && n == depth && pop_req_n) || (!pop_req_n && n == 0);
      if (do_pop) begin
        for (i = 0; i < depth - 1; i = i + 1) q[i] <= q[i+1];
      end
      if (do_push) q[do_pop ? n - 1 : n] <= data_in;
      n <= n + do_push - do_pop;
      err <= (err_mode == 2) ? bad : (err | bad);
    end
  endtask
  task clear;
    begin
      n <= 0; err <= 0;
      if (rst_mode < 2) for (i = 0; i < depth; i = i + 1) q[i] <= 0;
    end
  endtask
  generate if (rst_mode == 0 || rst_mode == 2) begin : g_a
    always @(posedge clk or negedge rst_n) if (!rst_n) clear; else step;
  end else begin : g_s
    always @(posedge clk) if (!rst_n) clear; else step;
  end endgenerate
  assign data_out     = q[0];
  assign empty        = (n == 0);
  assign almost_empty = (n <= ae_level);
  assign half_full    = (n >= (depth + 1) / 2);
  assign almost_full  = (n >= depth - af_level);
  assign full         = (n == depth);
  assign error        = err;
endmodule
