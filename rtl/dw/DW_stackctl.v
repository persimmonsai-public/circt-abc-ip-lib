// DW_stackctl -- synchronous (single-clock) stack (LIFO) controller, for an
// external RAM with a synchronous write port and an asynchronous read port
// (e.g. DW_ram_r_w_s_dff).
//   push_req_n / pop_req_n : active low. A push is accepted unless the stack
//     is full; a pop is accepted unless it is empty or a push is requested in
//     the same cycle (push wins; the pop request is then ignored).
//   we_n    = low in a cycle whose push is accepted (RAM write enable).
//   wr_addr = n (the free slot above the top), held at depth-1 when full.
//   rd_addr = n-1 (the top of stack), 0 when empty.
//   empty = (n == 0), full = (n == depth).
//   error: push while full, or pop (without a push) while empty.
//     err_mode 0: latched until reset;  1: that cycle only.
//   rst_mode: 0 asynchronous reset, 1 synchronous.
module DW_stackctl #(parameter depth = 8, parameter err_mode = 0,
                     parameter rst_mode = 0) (
  input                                      clk,
  input                                      rst_n,
  input                                      push_req_n,
  input                                      pop_req_n,
  output                                     we_n,
  output                                     empty,
  output                                     full,
  output                                     error,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] wr_addr,
  output [((depth > 1) ? $clog2(depth) : 1)-1:0] rd_addr
);
  localparam integer AW = (depth > 1) ? $clog2(depth) : 1;
  localparam integer CW = $clog2(depth + 1);

  reg [CW-1:0] cnt;
  reg          err_q;

  wire is_full  = (cnt == depth);
  wire is_empty = (cnt == 0);
  wire push = ~push_req_n & ~is_full;
  wire pop  = ~pop_req_n & push_req_n & ~is_empty;
  wire err_now = (~push_req_n & is_full) | (~pop_req_n & push_req_n & is_empty);

  wire [CW-1:0] cnt_d = push ? cnt + 1'b1 : pop ? cnt - 1'b1 : cnt;
  wire          err_d = (err_mode == 1) ? err_now : (err_q | err_now);
  wire [CW-1:0] top   = cnt - 1'b1;

  generate
    if (rst_mode == 0) begin : g_async
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin cnt <= {CW{1'b0}}; err_q <= 1'b0; end
        else        begin cnt <= cnt_d;      err_q <= err_d; end
    end else begin : g_sync
      always @(posedge clk)
        if (!rst_n) begin cnt <= {CW{1'b0}}; err_q <= 1'b0; end
        else        begin cnt <= cnt_d;      err_q <= err_d; end
    end
  endgenerate

  assign we_n    = ~push;
  assign wr_addr = is_full ? depth - 1 : cnt[AW-1:0];
  assign rd_addr = is_empty ? {AW{1'b0}} : top[AW-1:0];
  assign empty   = is_empty;
  assign full    = is_full;
  assign error   = err_q;
endmodule
