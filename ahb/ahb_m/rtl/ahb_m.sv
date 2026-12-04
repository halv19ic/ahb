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
input  logic [ADDR_W-1:0]   cmd_addr_i, 
input  logic                cmd_busy_i, 
input  logic [9:0]          cmd_burst_len_i, 

//User Write Data Interface
input  logic [DATA_W-1:0]   cmd_wdata_i, 
input  logic                cmd_wdata_vld_i,
output logic                cmd_wdata_ready_o, 
//User Read Data Interface
output logic [DATA_W-1:0]   cmd_rdata_o, 
output logic                cmd_rdata_vld_o, 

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
logic [ADDR_W-1:0]          cmd_addr_d; 
logic [DATA_W-1:0]          cmd_wdata_d; 
logic [9:0]                 cmd_burst_len_d; 

logic                       get_wdata;

logic [3:0]                 cmd_id_r;
logic [2:0]                 cmd_burst_r; 
logic                       cmd_write_r; 
logic [2:0]                 cmd_size_r; 
logic [3:0]                 cmd_prot_r; 
logic                       cmd_busy_r; 
logic [ADDR_W-1:0]          cmd_addr_r; 
logic [DATA_W-1:0]          cmd_wdata_r; 
logic [9:0]                 cmd_burst_len_r; 

logic [3:0]                 sel_cmd_id_d;
logic [2:0]                 sel_cmd_burst_d; 
logic                       sel_cmd_write_d; 
logic [2:0]                 sel_cmd_size_d; 
logic [3:0]                 sel_cmd_prot_d; 
logic                       sel_cmd_busy_d; 
logic [ADDR_W-1:0]          sel_cmd_addr_d; 
logic [DATA_W-1:0]          sel_cmd_wdata_d; 
logic [DATA_W-1:0]          hwdata_d; 
logic [9:0]                 sel_cmd_burst_len_d;
logic [9:0]                 burst_len_r; 
logic [9:0]                 burst_len; 
logic [DATA_W-1:0]          rdata; 

logic                       cmd_ready_d; 
logic                       store_vld;
logic                       can_issue;
logic                       start_transfer;
logic                       issue_buf;
logic                       issue_dir;
logic                       buf_vld_r;
logic                       buf_vld_d;

logic                       wr_en;
logic                       buf_pop;
logic                       wbuf_vld_r;
logic                       wbuf_vld_d;
logic                       issue_wbuf;
logic                       wstore_vld; 
logic                       issue_wdir; 
logic                       can_w_issue; 
logic                       cmd_wready_d; 
logic                       start_write;
//AHB Phase Logic
logic                       last_beat_d;
logic                       ap_done;
logic                       dp_vld_d;
logic                       dp_vld_r;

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

//Counter
logic                       bcnt_en;
logic                       bcnt_clr;
logic [9:0]                 bcnt_d;
logic [9:0]                 bcnt_r;
logic                       last_beat_r;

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

//AHB command Logic
logic [2:0]                 hburst_d;
logic [2:0]                 hsize_d;
logic                       hwrite_d;
logic [1:0]                 htrans_d;

//Transaction Generate Logic
logic                       idle_trans;
logic                       busy_trans;
logic                       nonseq_trans;
logic                       seq_trans;


//==========================================================
// Get New Command 
assign get_cmd      =   cmd_ready_o & cmd_vld_i;

// Store Command to Buffer 
assign store_vld    =   get_cmd   &   (~issue_dir);
assign buf_vld_d    =   store_vld ? 1'b1 :
                        issue_buf ? 1'b0 : buf_vld_r;
dff_rstn #(1) r_buf_pending (.clk(clk),  .rstn(rstn),  .d(buf_vld_d),  .q(buf_vld_r));

// AHB can issue a new command
assign can_issue    =   HREADY_i &
                        ((cur_state == ST_IDLE)   |
                        (cur_state == ST_SINGLE) |
                        ((cur_state == ST_BURST) & last_beat_r));

assign issue_buf    =    buf_vld_r & can_issue;
assign issue_dir    =   (~buf_vld_r)  & 
                        get_cmd       & 
                        can_issue;

assign cmd_id_d          =   store_vld ? cmd_id_i         :  cmd_id_r   ;   
assign cmd_burst_d       =   store_vld ? cmd_burst_i      :  cmd_burst_r;        
assign cmd_write_d       =   store_vld ? cmd_write_i      :  cmd_write_r;        
assign cmd_size_d        =   store_vld ? cmd_size_i       :  cmd_size_r ;    
assign cmd_prot_d        =   store_vld ? cmd_prot_i       :  cmd_prot_r ;     
assign cmd_addr_d        =   store_vld ? cmd_addr_i       :  cmd_addr_r ;     
assign cmd_burst_len_d   =   store_vld ? cmd_burst_len_i  :  cmd_burst_len_r;    

dff_rstn #(5)      r_buf_cmd_id    (.clk(clk), .rstn(rstn), .d(cmd_id_d),   .q(cmd_id_r));
dff_rstn #(3)      r_buf_burst     (.clk(clk), .rstn(rstn), .d(cmd_burst_d),.q(cmd_burst_r));
dff_rstn #(1)      r_buf_write     (.clk(clk), .rstn(rstn), .d(cmd_write_d),.q(cmd_write_r));
dff_rstn #(3)      r_buf_size      (.clk(clk), .rstn(rstn), .d(cmd_size_d), .q(cmd_size_r));
dff_rstn #(4)      r_buf_prot      (.clk(clk), .rstn(rstn), .d(cmd_prot_d), .q(cmd_prot_r));
dff_rstn #(ADDR_W) r_buf_addr      (.clk(clk), .rstn(rstn), .d(cmd_addr_d), .q(cmd_addr_r));
dff_rstn #(DATA_W) r_buf_burst_len (.clk(clk), .rstn(rstn), .d(cmd_burst_len_d),.q(cmd_burst_len_r));

//==========================================================
// Select Command Source
// 1.Command is retrieved in buffer 
// 2.Command is retrieved direct from input
assign sel_cmd_id_d          =   buf_vld_r ? cmd_id_r        : cmd_id_i   ;
assign sel_cmd_burst_d       =   buf_vld_r ? cmd_burst_r     : cmd_burst_i;     
assign sel_cmd_write_d       =   buf_vld_r ? cmd_write_r     : cmd_write_i;     
assign sel_cmd_size_d        =   buf_vld_r ? cmd_size_r      : cmd_size_i ; 
assign sel_cmd_prot_d        =   buf_vld_r ? cmd_prot_r      : cmd_prot_i ;  
assign sel_cmd_addr_d        =   buf_vld_r ? cmd_addr_r      : cmd_addr_i ;  
assign sel_cmd_burst_len_d   =   buf_vld_r ? cmd_burst_len_r : cmd_burst_len_i; 

//==========================================================
//Ready Get New Command
assign cmd_ready_d     =  (~buf_vld_d);
dff_rstn #(1) r_cmd_ready (.clk(clk), .rstn(rstn), .d(cmd_ready_d), .q(cmd_ready_o));

//==========================================================
//Start Transfer
assign start_transfer  =  issue_buf | issue_dir;

//===============================================
//Update New Command
assign hburst_d    =   start_transfer ? sel_cmd_burst_d : HBURST_o;
assign hsize_d     =   start_transfer ? sel_cmd_size_d  : HSIZE_o ;
assign hwrite_d    =   start_transfer ? sel_cmd_write_d : HWRITE_o;
assign burst_len   =   start_transfer ? sel_cmd_burst_len_d : burst_len_r;

dff_rstn #(3)  r_hburst (.clk(clk), .rstn(rstn), .d(hburst_d), .q(HBURST_o));
dff_rstn #(1)  r_write  (.clk(clk), .rstn(rstn), .d(hwrite_d), .q(HWRITE_o));
dff_rstn #(3)  r_hsize  (.clk(clk), .rstn(rstn), .d(hsize_d),  .q(HSIZE_o));
dff_rstn #(10) r_burst_len  (.clk(clk), .rstn(rstn), .d(burst_len),  .q(burst_len_r));

//===================================
//Get Write Data
assign get_wdata    =   cmd_wdata_ready_o & cmd_wdata_vld_i;

//Store Wdata to Buffer
assign wstore_vld   =   get_wdata  & (~issue_wdir);
assign wbuf_vld_d   =   wstore_vld ? 1'b1 :
                        issue_wbuf ? 1'b0 : wbuf_vld_r;
dff_rstn #(1) r_wbuf_pending (.clk(clk), .rstn(rstn), .d(wbuf_vld_d),.q(wbuf_vld_r));

//AHB can issue a write data
assign can_w_issue   =   ap_done       &   HWRITE_o; 
assign issue_wbuf    =   wbuf_vld_r    &   can_w_issue;
assign issue_wdir    =   (~wbuf_vld_r) &
                         get_wdata     &
                         can_w_issue;

assign start_write   =  issue_wbuf | issue_wdir;

assign cmd_wdata_d   =    wstore_vld ? cmd_wdata_i    :  cmd_wdata_r;    
dff_rstn #(DATA_W) r_buf_wdata(.clk(clk), .rstn(rstn), .d(cmd_wdata_d),.q(cmd_wdata_r));

assign cmd_wready_d = ~wbuf_vld_d;
dff_rstn #(1) r_cmd_wready (.clk(clk), .rstn(rstn), .d(cmd_wready_d), .q(cmd_wdata_ready_o));

assign sel_cmd_wdata_d   =  wbuf_vld_r ? cmd_wdata_r : cmd_wdata_i; 
assign hwdata_d = start_write ? sel_cmd_wdata_d : HWDATA_o;
dff_rstn #(DATA_W) r_wdata (.clk(clk), .rstn(rstn), .d(hwdata_d), .q(HWDATA_o));
//===============================================
//Read Data back to Master Side
logic           rd_en;

assign rd_en = HREADY_i     &
               (~HWRITE_o);  

assign rdata = rd_en ? HRDATA_i : cmd_rdata_o;
dff_rstn #(1) r_rdata_vld (.clk(clk), .rstn(rstn), .d(rd_en), .q(cmd_rdata_vld_o));
dff_rstn #(DATA_W) r_rdata (.clk(clk), .rstn(rstn), .d(rdata), .q(cmd_rdata_o));




//===================================
//Address Phase
assign ap_done   =   HTRANS_o[1]             &
                     (cur_state != ST_IDLE)  &
                     HREADY_i    ;
//Data Phase
assign dp_vld_d = HREADY_i ? ap_done : dp_vld_r;
dff_rstn #(1) r_dp_vld (.clk(clk), .rstn(rstn), .d(dp_vld_d), .q(dp_vld_r));

//===================================
//FSM 
assign nxt_trans_vld  = HREADY_i                & 
                        dp_vld_d                ;

assign err_resp = (HRESP_i & (~HREADY_i));

assign idle_to_single   = (start_transfer && (sel_cmd_burst_d == 3'b000))  & (cur_state == ST_IDLE); 
assign idle_to_burst    = (start_transfer && (sel_cmd_burst_d != 3'b000))  & (cur_state == ST_IDLE);  

assign single_to_idle   = nxt_trans_vld           & 
                          (~start_transfer)       &
                          (cur_state == ST_SINGLE);     
assign single_to_burst  = start_transfer             &
                          (sel_cmd_burst_d != 3'b000)&
                          (cur_state == ST_SINGLE)   ;     
assign burst_to_busy    = nxt_trans_vld              &
                          ap_done                    &
                          (cur_state == ST_BURST)    &
                          (cmd_busy_i);     
                          //(sel_cmd_busy_d & dp_vld_r);     

assign burst_to_single  = nxt_trans_vld              &
                          (cur_state   == ST_BURST)  &
                          (start_transfer)           &
                          (last_beat_r)              &
                          (sel_cmd_burst_d == 3'b000);
                         
assign busy_to_burst    =  (cur_state == ST_BUSY)   &
                            HREADY_i                &
                          ~(cmd_busy_i);     
assign busy_to_idle     = 1'b0;
assign burst_to_idle    = err_resp  | (nxt_trans_vld           &
                                      (cur_state == ST_BURST)  &
                                      (~start_transfer)        &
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
assign idle_trans   = (nxt_state  == ST_IDLE);
assign busy_trans   = (nxt_state  == ST_BUSY);
assign nonseq_trans = (nxt_state  == ST_SINGLE) |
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
assign addr_aligned  = (sel_cmd_size_d == 3'b000) ?  sel_cmd_addr_d                    :
                       (sel_cmd_size_d == 3'b001) ? {sel_cmd_addr_d[ADDR_W-1:1], 1'b0} :
                       (sel_cmd_size_d == 3'b010) ? {sel_cmd_addr_d[ADDR_W-1:2], 2'b0} :
                       (sel_cmd_size_d == 3'b011) ? {sel_cmd_addr_d[ADDR_W-1:3], 3'b0} :
                       (sel_cmd_size_d == 3'b100) ? {sel_cmd_addr_d[ADDR_W-1:4], 4'b0} :
                       (sel_cmd_size_d == 3'b101) ? {sel_cmd_addr_d[ADDR_W-1:5], 5'b0} :
                       (sel_cmd_size_d == 3'b110) ? {sel_cmd_addr_d[ADDR_W-1:6], 6'b0} :  {sel_cmd_addr_d[ADDR_W-1:7], 7'b0};

assign inc_burst_mode  = (cur_state == ST_BURST) & ((HBURST_o == HBURST_INCR)     | 
                                                    (HBURST_o == HBURST_INCR4)    |
                                                    (HBURST_o == HBURST_INCR8)    |
                                                    (HBURST_o == HBURST_INCR16));

assign wrap_burst_mode = (cur_state == ST_BURST) & ((HBURST_o == HBURST_WRAP4)    |
                                                    (HBURST_o == HBURST_WRAP8)    |
                                                    (HBURST_o == HBURST_WRAP16));

assign inc_burst_en  = inc_burst_mode &
                         nxt_trans_vld  &
                         (~last_beat_r);
assign wrap_burst_en = wrap_burst_mode &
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
assign haddr_d         = start_transfer  ? addr_aligned  :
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
dff_rstn #(10) r_bcnt (.clk(clk), .rstn(rstn), .d(bcnt_d), .q(bcnt_r));

assign last_beat_d = ((hburst_d[2:1] == 2'b01)  && (bcnt_d == 5'd3))  |
                     ((hburst_d[2:0] == 3'b001) && (bcnt_d == (burst_len_r - 1'b1)))  |   //undefined-length INCR
                     ((hburst_d[2:1] == 2'b10)  && (bcnt_d == 5'd7))  |
                     ((hburst_d[2:1] == 2'b11)  && (bcnt_d == 5'd15));
dff_rstn #(1) r_last_beat (.clk(clk), .rstn(rstn), .d(last_beat_d), .q(last_beat_r));


endmodule
