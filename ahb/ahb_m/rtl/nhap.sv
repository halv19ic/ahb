typedef struct packed {
    logic [3:0]        id;
    logic [2:0]        burst;
    logic              write;
    logic [2:0]        size;
    logic [3:0]        prot;
    logic              busy;
    logic [ADDR_W-1:0] addr;
    logic [DATA_W-1:0] wdata;
} cmd_t;

cmd_t cmd_in;
cmd_t cmd_buf_d, cmd_buf_r;
cmd_t issue_cmd;

logic buf_vld_d, buf_vld_r;
logic get_cmd;
logic issue_direct, issue_buffer;
logic can_issue;
logic start_transfer;

assign cmd_in = {cmd_id_i, cmd_burst_i, cmd_write_i,
                 cmd_size_i, cmd_prot_i, cmd_busy_i,
                 cmd_addr_i, cmd_wdata_i};
// FIFO handshake
assign get_cmd = cmd_ready_o & cmd_vld_i;

// AHB can issue a new command
assign can_issue = HREADY_i &
                   ((cur_state == ST_IDLE) |
                    (cur_state == ST_SINGLE) |
                    ((cur_state == ST_BURST) & last_beat_r));

// Priority: buffered command first
assign issue_buffer = buf_vld_r & can_issue;

assign issue_direct = ~buf_vld_r & get_cmd & can_issue;

assign start_transfer = issue_buffer | issue_direct;

// Select command
assign issue_cmd = buf_vld_r ? cmd_buf_r : cmd_in;

// Store accepted command if AHB cannot issue it
assign cmd_buf_d = (get_cmd & ~issue_direct) ? cmd_in : cmd_buf_r;

assign buf_vld_d = (get_cmd & ~issue_direct) ? 1'b1 :
                   issue_buffer              ? 1'b0 :
                                               buf_vld_r;

dff_rstn #($bits(cmd_t)) r_cmd_buf (.clk(clk), .rstn(rstn), .d(cmd_buf_d), .q(cmd_buf_r));

dff_rstn #(1) r_buf_vld (.clk(clk), .rstn(rstn), .d(buf_vld_d), .q(buf_vld_r));

// READY registered
assign cmd_ready_d = ~buf_vld_d;

dff_rstn #(1) r_cmd_ready (.clk(clk), .rstn(rstn), .d(cmd_ready_d), .q(cmd_ready_o));
