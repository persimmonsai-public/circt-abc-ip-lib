// DW_fifo_s1_sf -- synchronous (single-clock) FIFO with static flags and a
// flip-flop memory.
//   push_req_n / pop_req_n : active low. A push writes data_in when the FIFO
//     is not full, or when it is full and a pop happens in the same cycle;
//     a pop when empty is ignored.
//   data_out = the oldest word (valid when !empty).
//   Flags, from the word count n:
//     empty        n == 0              almost_empty n <= ae_level
//     half_full    n >= (depth+1)/2    almost_full  n >= depth - af_level
//     full         n == depth
//   error: push while full (without a pop) or pop while empty.
//     err_mode 0, 1: latched until reset;  2: that cycle only.
//     (err_mode 0's pointer-consistency check is not implemented: with
//     binary pointers and a count register there is no inconsistent state.)
//   rst_mode: 0 async reset incl. memory; 1 sync incl. memory;
//             2 async, memory not reset; 3 sync, memory not reset.
//   diag_n is accepted and ignored (tie high).
module DW_fifo_s1_sf #(parameter width = 8, parameter depth = 4,
                       parameter ae_level = 1, parameter af_level = 1,
                       parameter err_mode = 0, parameter rst_mode = 0) (
  input              clk,
  input              rst_n,
  input              push_req_n,
  input              pop_req_n,
  input              diag_n,
  input  [width-1:0] data_in,
  output             empty,
  output             almost_empty,
  output             half_full,
  output             almost_full,
  output             full,
  output             error,
  output [width-1:0] data_out
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);
  localparam [0:0] ASYNC   = (rst_mode == 0 || rst_mode == 2);
  localparam [0:0] MEM_RST = (rst_mode == 0 || rst_mode == 1);

  reg [AW-1:0]    wr_ptr, rd_ptr;
  reg [CW-1:0]    cnt;
  reg             err_q;
  reg [width-1:0] mem [0:depth-1];

  wire is_full  = (cnt == depth);
  wire is_empty = (cnt == 0);
  wire push = ~push_req_n & (~is_full | ~pop_req_n);
  wire pop  = ~pop_req_n & ~is_empty;
  wire err_now = (~push_req_n & is_full & pop_req_n) | (~pop_req_n & is_empty);

  // Pointer increment, wrapping at depth (no function: see doc/flow.md).
  wire [AW-1:0] wr_ptr_inc = (wr_ptr == depth - 1) ? {AW{1'b0}} : wr_ptr + 1'b1;
  wire [AW-1:0] rd_ptr_inc = (rd_ptr == depth - 1) ? {AW{1'b0}} : rd_ptr + 1'b1;

  wire [AW-1:0] wr_ptr_d = push ? wr_ptr_inc : wr_ptr;
  wire [AW-1:0] rd_ptr_d = pop  ? rd_ptr_inc : rd_ptr;
  wire [CW-1:0] cnt_d    = (push & ~pop) ? cnt + 1'b1
                         : (pop & ~push) ? cnt - 1'b1 : cnt;
  wire          err_d    = (err_mode == 2) ? err_now : (err_q | err_now);

  integer i;
  generate
    if (ASYNC) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          wr_ptr <= {AW{1'b0}}; rd_ptr <= {AW{1'b0}};
          cnt    <= {CW{1'b0}}; err_q  <= 1'b0;
        end else begin
          wr_ptr <= wr_ptr_d; rd_ptr <= rd_ptr_d;
          cnt    <= cnt_d;    err_q  <= err_d;
        end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin
          wr_ptr <= {AW{1'b0}}; rd_ptr <= {AW{1'b0}};
          cnt    <= {CW{1'b0}}; err_q  <= 1'b0;
        end else begin
          wr_ptr <= wr_ptr_d; rd_ptr <= rd_ptr_d;
          cnt    <= cnt_d;    err_q  <= err_d;
        end
    end
    if (MEM_RST && ASYNC) begin : g_mem_arst
      always @(posedge clk or negedge rst_n)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {width{1'b0}};
        else if (push)
          mem[wr_ptr] <= data_in;
    end else if (MEM_RST) begin : g_mem_srst
      always @(posedge clk)
        if (!rst_n)
          for (i = 0; i < depth; i = i + 1) mem[i] <= {width{1'b0}};
        else if (push)
          mem[wr_ptr] <= data_in;
    end else begin : g_mem
      always @(posedge clk)
        if (push) mem[wr_ptr] <= data_in;
    end
  endgenerate

  assign data_out     = mem[rd_ptr];
  assign empty        = is_empty;
  assign almost_empty = (cnt <= ae_level);
  assign half_full    = (cnt >= (depth + 1) / 2);
  assign almost_full  = (cnt >= depth - af_level);
  assign full         = is_full;
  assign error        = err_q;
endmodule
