//==============================================================================
// Company      : 
// File         : ahb_m_v2.sv
// Author       : vinhha
// Created      : 2026-11-15
// Last Modified: 2026-11-29
//HSIZE [2:0] indicates the size of data transfer
//HSIZE [2:0] = 3'b000 - 1 byte
//HSIZE [2:0] = 3'b001 - Halfword
//HSIZE [2:0] = 3'b010 - Word  
//HSIZE [2:0] = 3'b011 - DoubleWord  
//HSIZE [2:0] = 3'b100 - 4-Word Line  
//HSIZE [2:0] = 3'b101 - 8-Word Line  

//INCR   = 3'b001;
//WRAP4  = 3'b010;
//INCR4  = 3'b011;
//WRAP8  = 3'b100;
//INCR8  = 3'b101;
//WRAP16 = 3'b110;
//INCR16 = 3'b111
module ahb_m #(
parameter   DATA_W =32,
parameter   ADDR_W =32
)( 

input  logic                clk, 
input  logic                rstn,

//User command Inteface
output logic                cmd_ready_o,
input  logic                cmd_vld_i,
input  logic [3:0]          cmd_id_i,
input  logic [2:0]          cmd_burst_i, 
input  logic                cmd_write_i, 
input  logic [2:0]          cmd_size_i, 
input  logic [3:0]          cmd_prot_i, 
input  logic                cmd_busy_i, 
input  logic [ADDR_W-1:0]   cmd_addr_i, 
input  logic [DATA_W-1:0]   cmd_wdata_i, 
//output logic [DATA_W-1:0]   cmd_rdata_o, 
//output logic                cmd_rdata_vld_o, 

//AHB Interface
output logic [ADDR_W-1:0]   HADDR_o, 
output logic [2:0]          HBURST_o, 
output logic [2:0]          HSIZE_o, 
output logic [1:0]          HTRANS_o, 
output logic [3:0]          HPROT_o, 
output logic                HSMARTLOCK_o , 
output logic                HWRITE_o , 
output logic [DATA_W-1:0]   HWDATA_o,
input  logic                HREADY_i, 
input  logic [DATA_W-1:0]   HRDATA_i, 
input  logic                HRESP_i 
); 

//Localparam of HBURST TYPE
localparam [2:0] HBURST_INCR   = 3'b001;
localparam [2:0] HBURST_WRAP4  = 3'b010;
localparam [2:0] HBURST_INCR4  = 3'b011;
localparam [2:0] HBURST_WRAP8  = 3'b100;
localparam [2:0] HBURST_INCR8  = 3'b101;
localparam [2:0] HBURST_WRAP16 = 3'b110;
localparam [2:0] HBURST_INCR16 = 3'b111;

//-Transfer Type 
localparam [1:0] IDLE_TRANS   = 2'b00;
localparam [1:0] BUSY_TRANS   = 2'b01;
localparam [1:0] NONSEQ_TRANS = 2'b10;
localparam [1:0] SEQ_TRANS    = 2'b11;

//Internal Logic
logic                       get_cmd;
logic                       start_transfer;
logic                       cmd_ready_d;
logic                       last_beat_d;
logic                       ap_done;
logic                       dp_vld_d;
logic                       dp_vld_r;

//AHB command Logic
logic [2:0]                 hburst_d;
logic [2:0]                 hsize_d;
logic                       hwrite_d;
logic [1:0]                 htrans_d;

//FSM logic
logic                       idle_to_single;
logic                       idle_to_burst;
logic                       single_to_idle;
logic                       single_to_burst;
logic                       burst_to_idle;
logic                       burst_to_busy;
logic                       burst_to_single; 
logic                       busy_to_burst;
logic                       busy_to_idle;
logic                       nxt_trans_vld;
logic                       err_resp;

typedef enum logic [1:0] {
                            ST_IDLE   = 2'b00,
                            ST_BUSY   = 2'b01,
                            ST_SINGLE = 2'b10,
                            ST_BURST  = 2'b11
} state;

state                       nxt_state;
state                       current_state;
logic                       [1:0] cur_state;

//Transaction Generate Logic
logic                       idle_trans;
logic                       busy_trans;
logic                       nonseq_trans;
logic                       seq_trans;

//Address Logic
logic [ADDR_W-1:0]          haddr_d;
logic [ADDR_W-1:0]          haddr_r;
logic [ADDR_W-1:0]          addr_base;
logic [11:0]                addr_bound;
logic [ADDR_W-1:0]          addr_wrap_point;
logic [ADDR_W-1:0]          addr_store;
logic [ADDR_W-1:0]          addr_aligned;
logic                       wrap_burst_en; 
logic [ADDR_W-1:0]          nxt_addr;
logic [ADDR_W-1:0]          nxt_addr_incr;
logic [ADDR_W-1:0]          nxt_addr_wrap;
logic                       inc_burst_mode;
logic                       wrap_burst_mode;
logic                       inc_burst_en;
logic [7:0]                 bit_mask;
logic [ADDR_W-1:0]          wrap_type;
logic [ADDR_W-1:0]          operand_a;
logic [ADDR_W-1:0]          operand_b;
logic                       wrap_en;

//Counter
logic                       bcnt_en;
logic                       bcnt_clr;
logic [4:0]                 bcnt_d;
logic [4:0]                 bcnt_r;
logic                       last_beat_r;

//===============================================
//Handshake
assign get_cmd        = cmd_ready_o & 
                        cmd_vld_i   &
                        HREADY_i;

assign start_transfer = get_cmd;
assign cmd_ready_d    = (nxt_state  == ST_IDLE)   |
                        (nxt_state  == ST_SINGLE) |
                        ((nxt_state == ST_BURST) & last_beat_d); 
dff_rstn #(1) r_cmd_ready (.clk(clk), .rstn(rstn), .d(cmd_ready_d), .q(cmd_ready_o));

//===============================================
//Update New Command

//Hburst
assign hburst_d = start_transfer ? cmd_burst_i : HBURST_o;
dff_rstn #(3) r_hburst (.clk(clk), .rstn(rstn), .d(hburst_d), .q(HBURST_o));
//Hsize
assign hsize_d = start_transfer ? cmd_size_i : HSIZE_o ;
dff_rstn #(3) r_hsize (.clk(clk), .rstn(rstn), .d(hsize_d), .q(HSIZE_o));
//Read/Write
assign hwrite_d = start_transfer ? cmd_write_i : HWRITE_o;
dff_rstn #(1) r_write (.clk(clk), .rstn(rstn), .d(hwrite_d), .q(HWRITE_o));
//Write Data
dff_rstn #(DATA_W) r_wdata (.clk(clk), .rstn(rstn), .d(cmd_wdata_i), .q(HWDATA_o));

//===================================
//Address Phase
assign ap_done = HTRANS_o[1] &
                 (cur_state != ST_IDLE)    &
                 HREADY_i    ;
//Data Phase
assign dp_vld_d = HREADY_i ? ap_done : dp_vld_r;
dff_rstn #(1) r_dp_vld (.clk(clk), .rstn(rstn), .d(dp_vld_d), .q(dp_vld_r));

//===================================
//FSM 
assign nxt_trans_vld  = HREADY_i                & 
                        dp_vld_d                ;

assign  err_resp = (HRESP_i & (~HREADY_i));

assign idle_to_single = (start_transfer && (cmd_burst_i == 3'b000))  & (cur_state == ST_IDLE); 
assign idle_to_burst  = (start_transfer && (cmd_burst_i != 3'b000))  & (cur_state == ST_IDLE);  

assign single_to_idle = nxt_trans_vld           & 
                        (~start_transfer)       &
                        (cur_state == ST_SINGLE);     

assign single_to_burst= start_transfer          &
                        (cmd_burst_i != 3'b000) &
                        (cur_state == ST_SINGLE);     
                        
assign burst_to_idle  = err_resp  | (nxt_trans_vld           &
                                    (cur_state == ST_BURST)  &
                                    last_beat_r);     

assign burst_to_busy  = nxt_trans_vld           &
                        (cur_state == ST_BURST) &
                        (cmd_busy_i & dp_vld_r);     

assign burst_to_single  = nxt_trans_vld             &
                          (cur_state   == ST_BURST) &
                          (cmd_burst_i == 3'b000);
                          
                         
assign busy_to_burst  =  (cur_state == ST_BUSY)  &
                        ~(cmd_busy_i);     
assign busy_to_idle   = 1'b0;

always_comb begin 
case(cur_state) 
    ST_IDLE:    nxt_state = idle_to_single  ? ST_SINGLE : 
                            idle_to_burst   ? ST_BURST  : ST_IDLE;

    ST_SINGLE:  nxt_state = single_to_burst ? ST_BURST  : 
                            single_to_idle  ? ST_IDLE   : ST_SINGLE;

    ST_BURST:   nxt_state = burst_to_idle   ? ST_IDLE   :          
                            burst_to_single ? ST_SINGLE :          
                            burst_to_busy   ? ST_BUSY   : ST_BURST;
    ST_BUSY:    nxt_state = busy_to_burst   ? ST_BURST  :    
                            busy_to_idle    ? ST_IDLE   : ST_BUSY;
    default: nxt_state = ST_IDLE;
endcase 
end

dff_rstn #(2) r_state (.clk(clk), .rstn(rstn), .d(nxt_state), .q(cur_state));

//This code to show the state in waveform for easily debug
assign current_state = (cur_state == 2'b00) ? ST_IDLE : 
                       (cur_state == 2'b01) ? ST_BUSY : 
                       (cur_state == 2'b10) ? ST_SINGLE :  ST_BURST;

//===================================
//Transaction_Generator

assign idle_trans   = (nxt_state == ST_IDLE);
assign busy_trans   = (nxt_state == ST_BUSY);
assign nonseq_trans = (nxt_state == ST_SINGLE) |
                      ((nxt_state == ST_BURST) & bcnt_d == 5'd0) ;
assign seq_trans    = ((nxt_state == ST_BURST) & (bcnt_d != 5'd0)); 
                      //((nxt_state == BURST) & (bcnt_d == 5'd1));

assign htrans_d = idle_trans   ? IDLE_TRANS   : 
                  busy_trans   ? BUSY_TRANS   :
                  nonseq_trans ? NONSEQ_TRANS : 
                  seq_trans    ? SEQ_TRANS    : IDLE_TRANS;

dff_rstn #(2) r_htrans (.clk(clk), .rstn(rstn), .d(htrans_d), .q(HTRANS_o));

//===================================
//Address Generator

//Address Alignment 
assign addr_aligned  = (HSIZE_o == 3'b000) ? cmd_addr_i                     :
                       (HSIZE_o == 3'b001) ? {cmd_addr_i[ADDR_W-1:1], 1'b0} :
                       (HSIZE_o == 3'b010) ? {cmd_addr_i[ADDR_W-1:2], 2'b0} :
                       (HSIZE_o == 3'b011) ? {cmd_addr_i[ADDR_W-1:3], 3'b0} :
                       (HSIZE_o == 3'b100) ? {cmd_addr_i[ADDR_W-1:4], 4'b0} :
                       (HSIZE_o == 3'b101) ? {cmd_addr_i[ADDR_W-1:5], 5'b0} :
                       (HSIZE_o == 3'b110) ? {cmd_addr_i[ADDR_W-1:6], 6'b0} :  {cmd_addr_i[ADDR_W-1:7], 7'b0};

assign inc_burst_mode  = (cur_state == ST_BURST) & ((hburst_d == HBURST_INCR)     | 
                                                    (hburst_d == HBURST_INCR4)    |
                                                    (hburst_d == HBURST_INCR8)    |
                                                    (hburst_d == HBURST_INCR16));

assign wrap_burst_mode = (cur_state == ST_BURST) & ((hburst_d == HBURST_WRAP4)    |
                                                    (hburst_d == HBURST_WRAP8)    |
                                                    (hburst_d == HBURST_WRAP16));

assign inc_burst_en    = inc_burst_mode &
                         nxt_trans_vld  &
                         (~last_beat_r);
assign wrap_burst_en   = wrap_burst_mode &
                         nxt_trans_vld   &
                         (~last_beat_r);

assign nxt_addr_incr = ((HSIZE_o == 3'b000) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd1 )  : 
                       ((HSIZE_o == 3'b001) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd2 )  :
                       ((HSIZE_o == 3'b010) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd4 )  :
                       ((HSIZE_o == 3'b011) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd8 )  :
                       ((HSIZE_o == 3'b100) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd16)  :
                       ((HSIZE_o == 3'b101) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd32)  :
                       ((HSIZE_o == 3'b110) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd64)  : 
                       ((HSIZE_o == 3'b111) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd128) : HADDR_o;

assign wrap_type     = (wrap_burst_mode & (hburst_d == HBURST_WRAP4))  ? 4'b0010 :
                       (wrap_burst_mode & (hburst_d == HBURST_WRAP8))  ? 4'b0100 :
                       (wrap_burst_mode & (hburst_d == HBURST_WRAP16)) ? 4'b1000 : 4'b0000;

assign addr_bound    = ((hsize_d == 3'b000) & wrap_burst_mode) ?  (wrap_type << 4'd1)  : 
                       ((hsize_d == 3'b001) & wrap_burst_mode) ?  (wrap_type << 4'd2)  :
                       ((hsize_d == 3'b010) & wrap_burst_mode) ?  (wrap_type << 4'd3)  :
                       ((hsize_d == 3'b011) & wrap_burst_mode) ?  (wrap_type << 4'd4)  :
                       ((hsize_d == 3'b100) & wrap_burst_mode) ?  (wrap_type << 4'd5)  :
                       ((hsize_d == 3'b101) & wrap_burst_mode) ?  (wrap_type << 4'd6)  :
                       ((hsize_d == 3'b110) & wrap_burst_mode) ?  (wrap_type << 4'd7)  : 
                       ((hsize_d == 3'b111) & wrap_burst_mode) ?  (wrap_type << 4'd8)  : '0;

assign operand_a     = (wrap_burst_mode & (hburst_d == HBURST_WRAP4))  ? {{(ADDR_W-1){1'b1}}, 1'b0}:
                       (wrap_burst_mode & (hburst_d == HBURST_WRAP8))  ? {{(ADDR_W-2){1'b1}}, 2'b0}:
                       (wrap_burst_mode & (hburst_d == HBURST_WRAP16)) ? {{(ADDR_W-3){1'b1}}, 3'b0}: '0;

assign operand_b     = ((hsize_d == 3'b000) & wrap_burst_mode) ?  (operand_a << 4'd1)  : 
                       ((hsize_d == 3'b001) & wrap_burst_mode) ?  (operand_a << 4'd2)  :
                       ((hsize_d == 3'b010) & wrap_burst_mode) ?  (operand_a << 4'd3)  :
                       ((hsize_d == 3'b011) & wrap_burst_mode) ?  (operand_a << 4'd4)  :
                       ((hsize_d == 3'b100) & wrap_burst_mode) ?  (operand_a << 4'd5)  :
                       ((hsize_d == 3'b101) & wrap_burst_mode) ?  (operand_a << 4'd6)  :
                       ((hsize_d == 3'b110) & wrap_burst_mode) ?  (operand_a << 4'd7)  : 
                       ((hsize_d == 3'b111) & wrap_burst_mode) ?  (operand_a << 4'd8)  : '0;

assign addr_store = start_transfer ? addr_aligned : haddr_r;
dff_rstn #(ADDR_W) r_haddr_1 (.clk(clk), .rstn(rstn), .d(addr_store), .q(haddr_r));

assign addr_base       =  haddr_r   &  (operand_b); 
assign addr_wrap_point =  addr_base +  (addr_bound - 1'd1);
assign wrap_en         = (nxt_addr_incr >  addr_wrap_point) & 
                         (cur_state == ST_BURST); 
assign nxt_addr_wrap   = wrap_en ? addr_base : nxt_addr_incr;
assign haddr_d         = start_transfer      ? addr_aligned  :
                         wrap_burst_en   ? nxt_addr_wrap :       
                         inc_burst_en    ? nxt_addr_incr : HADDR_o;
dff_rstn #(ADDR_W) r_haddr (.clk(clk), .rstn(rstn), .d(haddr_d), .q(HADDR_o));

//===================================
// Beat Counter
assign bcnt_en  =   ap_done       &
                    (~last_beat_r);

assign bcnt_clr = start_transfer |
                  err_resp;
assign bcnt_d   = bcnt_clr ? '0 : 
                  (bcnt_en)  ? (bcnt_r + 1'b1) : bcnt_r;
dff_rstn #(5) r_bcnt (.clk(clk), .rstn(rstn), .d(bcnt_d), .q(bcnt_r));

assign last_beat_d =
                        ((hburst_d[2:1] == 2'b01) && (bcnt_d == 5'd3))  |
                        ((hburst_d[2:1] == 2'b10) && (bcnt_d == 5'd7))  |
                        ((hburst_d[2:1] == 2'b11) && (bcnt_d == 5'd15));
dff_rstn #(1) r_last_beat (.clk(clk), .rstn(rstn), .d(last_beat_d), .q(last_beat_r));
endmodule

