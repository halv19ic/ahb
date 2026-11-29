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

//Store Command Logic
logic                       get_cmd;
logic [3:0]                 cmd_id_d;
logic [2:0]                 cmd_burst_d; 
logic                       cmd_write_d; 
logic [2:0]                 cmd_size_d; 
logic [3:0]                 cmd_prot_d; 
logic                       cmd_busy_d; 
logic [ADDR_W-1:0]          cmd_addr_d, 
logic [DATA_W-1:0]          cmd_wdata_d; 
logic [3:0]                 cmd_id_r;
logic [2:0]                 cmd_burst_r; 
logic                       cmd_write_r; 
logic [2:0]                 cmd_size_r; 
logic [3:0]                 cmd_prot_r; 
logic                       cmd_busy_r; 
logic [ADDR_W-1:0]          cmd_addr_r, 
logic [DATA_W-1:0]          cmd_wdata_r; 
logic [DATA_W-1:0]          cmd_ready_d; 
logic                       store_vld_d;
logic                       store_vld_r;
logic                       start_transfer;
logic                       issue_buf;
logic                       issue_dir;
logic                       buf_vld_r;
logic                       buf_vld_d;

//AHB Phase Logic
logic                       last_beat_d;
logic                       ap_done;
logic                       dp_vld_d;
logic                       dp_vld_r;

//FSM logic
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
//==========================================================
// FIFO handshake
assign get_cmd = cmd_ready_o & cmd_vld_i;

//Store to Buffer 
assign store_vld = get_cmd & (~issue_dir);
assign buf_vld_d = store_vld  ? 1'b1 :
                   issue_buf ? 1'b0 : buf_vld_r;
dff_rstn #(DATA_W) r_buf_pending (.clk(clk), .rstn(rstn), .d(buf_vld_d),.q(buf_vld_r));

// AHB can issue a new command
assign can_issue =   HREADY_i &
                   ((cur_state == ST_IDLE)   |
                    (cur_state == ST_SINGLE) |
                    ((cur_state == ST_BURST) & last_beat_r));

assign issue_buf =  buf_vld_r & can_issue;
assign issue_dir = (~buf_vld_r)  & 
                    get_cmd      & 
                    can_issue;

assign cmd_id_d     = store_vld ? cmd_id_i     :  cmd_id_r   ;   
assign cmd_burst_d  = store_vld ? cmd_burst_i  :  cmd_burst_r;        
assign cmd_write_d  = store_vld ? cmd_write_i  :  cmd_write_r;        
assign cmd_size_d   = store_vld ? cmd_size_i   :  cmd_size_r ;    
assign cmd_prot_d   = store_vld ? cmd_prot_i   :  cmd_prot_r ;     
assign cmd_busy_d   = store_vld ? cmd_busy_i   :  cmd_busy_r ;     
assign cmd_addr_d   = store_vld ? cmd_addr_i   :  cmd_addr_r ;     
assign cmd_wdata_d  = store_vld ? cmd_wdata_i  :  cmd_wdata_r;    

dff_rstn #(5)       r_buf_cmd_id(.clk(clk), .rstn(rstn), .d(cmd_id_d),   .q(cmd_id_r));
dff_rstn #(3)       r_buf_burst (.clk(clk), .rstn(rstn), .d(cmd_burst_d),.q(cmd_burst_r));
dff_rstn #(1)       r_buf_write (.clk(clk), .rstn(rstn), .d(cmd_write_d),.q(cmd_write_r));
dff_rstn #(3)       r_buf_size  (.clk(clk), .rstn(rstn), .d(cmd_size_d), .q(cmd_size_r));
dff_rstn #(4)       r_buf_prot  (.clk(clk), .rstn(rstn), .d(cmd_prot_d), .q(cmd_prot_r));
dff_rstn #(1)       r_buf_busy  (.clk(clk), .rstn(rstn), .d(cmd_busy_d), .q(cmd_busy_r));
dff_rstn #(ADDR_W)  r_buf_addr  (.clk(clk), .rstn(rstn), .d(cmd_addr_d), .q(cmd_addr_r));
dff_rstn #(DATA_W)  r_buf_wdata (.clk(clk), .rstn(rstn), .d(cmd_wdata_d),.q(cmd_wdata_r));

//==========================================================
//Select Command Source
//1.Command is retrieved in buffer 
//2.Command is retrieved direct from input
assign sel_cmd_id_d     = buf_vld_r ? cmd_id_r    :  cmd_id_i   ;
assign sel_cmd_burst_d  = buf_vld_r ? cmd_burst_r :  cmd_burst_i;     
assign sel_cmd_write_d  = buf_vld_r ? cmd_write_r :  cmd_write_i;     
assign sel_cmd_size_d   = buf_vld_r ? cmd_size_r  :  cmd_size_i ; 
assign sel_cmd_prot_d   = buf_vld_r ? cmd_prot_r  :  cmd_prot_i ;  
assign sel_cmd_busy_d   = buf_vld_r ? cmd_busy_r  :  cmd_busy_i ;  
assign sel_cmd_addr_d   = buf_vld_r ? cmd_addr_r  :  cmd_addr_i ;  
assign sel_cmd_wdata_d  = buf_vld_r ? cmd_wdata_r :  cmd_wdata_i; 




//==========================================================
//Ready Get New Command
assign cmd_ready_d = ~buf_vld_d;
dff_rstn #(1) r_cmd_ready (.clk(clk), .rstn(rstn), .d(cmd_ready_d), .q(cmd_ready_o));

//==========================================================
//Start Transfer
assign start_transfer  = issue_buf | issue_dir;

//===============================================
//Update New Command
assign hburst_d = start_transfer ? sel_cmd_burst_d : HBURST_o;
assign hsize_d  = start_transfer ? sel_cmd_size_d  : HSIZE_o ;
assign hwrite_d = start_transfer ? sel_cmd_write_d : HWRITE_o;

dff_rstn #(3)      r_hburst (.clk(clk), .rstn(rstn), .d(hburst_d), .q(HBURST_o));
dff_rstn #(1)      r_write  (.clk(clk), .rstn(rstn), .d(hwrite_d), .q(HWRITE_o));
dff_rstn #(3)      r_hsize  (.clk(clk), .rstn(rstn), .d(hsize_d),  .q(HSIZE_o));
dff_rstn #(DATA_W) r_wdata  (.clk(clk), .rstn(rstn), .d(sel_cmd_wdata_d), .q(HWDATA_o));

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

assign idle_to_single   = (start_transfer && (sel_cmd_burst_d == 3'b000))  & (cur_state == ST_IDLE); 
assign idle_to_burst    = (start_transfer && (sel_cmd_burst_d != 3'b000))  & (cur_state == ST_IDLE);  

assign single_to_idle   = nxt_trans_vld           & 
                          (~start_transfer)       &
                          (cur_state == ST_SINGLE);     
assign single_to_burst  = start_transfer             &
                          (sel_cmd_burst_d != 3'b000)&
                          (cur_state == ST_SINGLE)   ;     
assign burst_to_busy    = nxt_trans_vld              &
                          (cur_state == ST_BURST)    &
                          (sel_cmd_busy_d & dp_vld_r);     

assign burst_to_single  = nxt_trans_vld              &
                          (cur_state   == ST_BURST)  &
                          (sel_cmd_burst_d == 3'b000);
                         
assign busy_to_burst    =  (cur_state == ST_BUSY)&
                          ~(sel_cmd_busy_d);     
assign busy_to_idle     = 1'b0;
assign burst_to_idle    = err_resp  | (nxt_trans_vld          &
                                    (cur_state == ST_BURST)  &
                                    last_beat_r);     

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
endmodule
