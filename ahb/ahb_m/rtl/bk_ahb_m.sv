//==============================================================================
// Company      : 
// File         : ahb_m_v2.sv
// Author       : vinhha
// Created      : 2026-11-15
// Last Modified: 2026-11-28
//==============================================================================
// Description  :
//
//==============================================================================

//Outline
//FSM
//Beat_Counter
//ADDRESS_GENERATOR
//Transaction_Generator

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
//INCR16 = 3'b111;



module ahb_m #(
parameter   DATA_W =32,
parameter   ADDR_W =32 
)( 

input  logic                clk, 
input  logic                rstn,

//User command Inteface
output logic                cmd_ready_o,
input  logic                cmd_start_i,
input  logic                cmd_vld_i,
input  logic [3:0]          cmd_id_i,// define later
input  logic [2:0]          burst_i, 
input  logic                write_i, 
input  logic [2:0]          size_i, 
input  logic [3:0]          prot_i, 
input  logic                busy_i, 
//User Address
input  logic [ADDR_W-1:0]   addr_i, 
//User Data
input  logic [DATA_W-1:0]   wdata_i, 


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
//localparam
localparam [2:0] HBURST_INCR   = 3'b001;
localparam [2:0] HBURST_WRAP4  = 3'b010;
localparam [2:0] HBURST_INCR4  = 3'b011;
localparam [2:0] HBURST_WRAP8  = 3'b100;
localparam [2:0] HBURST_INCR8  = 3'b101;
localparam [2:0] HBURST_WRAP16 = 3'b110;
localparam [2:0] HBURST_INCR16 = 3'b111;


//All transfers in a burst must be
//Command & Address Declared
logic                       start_transfer;
logic                       ap_done;
logic                       cmd_started_d;
logic                       cmd_started_r;
logic                       cmd_last_ap;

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
logic [2:0]                 hburst_d;
logic [2:0]                 hsize_d;
logic [1:0]                 htrans_d;
logic                       hwrite_d;
logic [3:0]                 hprot_d;
logic [DATA_W-1:0]          cmd_wdata_d;
logic [DATA_W-1:0]          cmd_wdata_r;
logic [DATA_W-1:0]          hwdata_d;

//Counter
logic                       bcnt_en;
logic                       bcnt_clr;
logic [4:0]                 bcnt_d;
logic [4:0]                 bcnt_r;
logic                       last_beat;
typedef enum logic [1:0] {
    ST_IDLE   = 2'b00,
    ST_BUSY   = 2'b01,
    ST_SINGLE = 2'b10,
    ST_BURST  = 2'b11
} state;

state nxt_state;
state current_state;
logic [1:0] cur_state;

//===================================
//FSM
logic                   burst_to_busy;
logic                   busy_to_burst;

// A command can replace the current command on its final address edge.
assign ap_done        = HTRANS_o[1] & 
                        HREADY_i    & 
                        (~HRESP_i);
assign cmd_last_ap    = ap_done                              & 
                        ((cur_state == ST_SINGLE) | last_beat);

assign burst_to_busy  = ap_done & (cur_state == ST_BURST) & ~last_beat & busy_i;
assign busy_to_burst  = (cur_state == ST_BUSY) & HREADY_i & ~busy_i;

assign nxt_state = HRESP_i        ? ST_IDLE   :
                   start_transfer ? ((burst_i == 3'b000) ? ST_SINGLE : ST_BURST) :
                   cmd_last_ap    ? ST_IDLE   :
                   burst_to_busy  ? ST_BUSY   :
                   busy_to_burst  ? ST_BURST  : current_state;

dff_rstn #(2) r_state (.clk(clk), .rstn(rstn), .d(nxt_state), .q(cur_state));

//This code to show the state in waveform for easily debug
assign current_state = (cur_state == 2'b00) ? ST_IDLE :
                       (cur_state == 2'b01) ? ST_BUSY :
                       (cur_state == 2'b10) ? ST_SINGLE : ST_BURST;

//===================================
//Update New Command
//===================================
assign cmd_started_d = cmd_started_r | cmd_start_i;
dff_rstn #(1) r_cmd_start (.clk(clk), .rstn(rstn), .d(cmd_started_d), .q(cmd_started_r));

// The FIFO must present its head before the handshake and pop on valid & ready.
assign cmd_ready_o    = rstn & (cmd_started_r | cmd_start_i) & HREADY_i & ~HRESP_i &
                        ((cur_state == ST_IDLE) | cmd_last_ap |
                         (ap_done & (HBURST_o == HBURST_INCR)));

assign start_transfer = cmd_vld_i & cmd_ready_o;

//===================================
//Latch Command
//Hburst
assign hburst_d = start_transfer ? burst_i : HBURST_o;
dff_rstn #(3) r_hburst (.clk(clk), .rstn(rstn), .d(hburst_d), .q(HBURST_o));
//Hsize
assign hsize_d = start_transfer ? size_i : HSIZE_o ;
dff_rstn #(3) r_hsize (.clk(clk), .rstn(rstn), .d(hsize_d), .q(HSIZE_o));
//Read/Write
assign hwrite_d = start_transfer ? write_i : HWRITE_o;
dff_rstn #(1) r_write (.clk(clk), .rstn(rstn), .d(hwrite_d), .q(HWRITE_o));
//Protection
assign hprot_d = start_transfer ? prot_i : HPROT_o;
dff_rstn #(4) r_hprot (.clk(clk), .rstn(rstn), .d(hprot_d), .q(HPROT_o));
assign HSMARTLOCK_o = 1'b0;

// One write value per command. Move it to the data phase with each address.
assign cmd_wdata_d = start_transfer ? wdata_i : cmd_wdata_r;
assign hwdata_d    = (ap_done & HWRITE_o) ? cmd_wdata_r : HWDATA_o;
dff_rstn #(DATA_W) r_cmd_wdata (.clk(clk), .rstn(rstn), .d(cmd_wdata_d), .q(cmd_wdata_r));
dff_rstn #(DATA_W) r_wdata (.clk(clk), .rstn(rstn), .d(hwdata_d), .q(HWDATA_o));

//===================================
//Transaction_Generator

//-Transfer Type 
localparam [1:0] IDLE_TRANS   = 2'b00;
localparam [1:0] BUSY_TRANS   = 2'b01;
localparam [1:0] NONSEQ_TRANS = 2'b10;
localparam [1:0] SEQ_TRANS    = 2'b11;

assign htrans_d = (nxt_state == ST_IDLE) ? IDLE_TRANS   :
                  start_transfer        ? NONSEQ_TRANS :
                  ~HREADY_i             ? HTRANS_o     :
                  (nxt_state == ST_BUSY) ? BUSY_TRANS   : SEQ_TRANS;

dff_rstn #(2) r_htrans (.clk(clk), .rstn(rstn), .d(htrans_d), .q(HTRANS_o));

//===================================
// Beat_Counter
assign bcnt_en  = ap_done & (cur_state == ST_BURST) &
                  (~last_beat) & (HBURST_o != HBURST_INCR);
assign bcnt_clr = start_transfer | HRESP_i;
assign bcnt_d   = bcnt_clr ? '0 :
                  (bcnt_en) ? (bcnt_r + 1'b1) : bcnt_r;
dff_rstn #(5) r_bcnt (.clk(clk), .rstn(rstn), .d(bcnt_d), .q(bcnt_r));

assign last_beat =  ((HBURST_o[2:1] == 2'b01)  && (bcnt_r == 5'd3))              | //WRAP4 or INCR4
                    ((HBURST_o[2:1] == 2'b10)  && (bcnt_r == 5'd7))              | //WRAP8 or INCR8
                    ((HBURST_o[2:1] == 2'b11)  && (bcnt_r == 5'd15));              //WRAP16 or INCR16

//===================================
//• ADDRESS_GENERATOR

//All transfers in a burst must be aligned to the address boundary equal to the size of the transfer. For example, word 
//transfers must align to word address boundaries (HADDR[1:0] = 0b00), and halfword transfers to halfword address 
//boundaries (HADDR[0] = 0). 

assign addr_aligned  = (hsize_d == 3'b000) ? addr_i                     :
                       (hsize_d == 3'b001) ? {addr_i[ADDR_W-1:1], 1'b0} :
                       (hsize_d == 3'b010) ? {addr_i[ADDR_W-1:2], 2'b0} :
                       (hsize_d == 3'b011) ? {addr_i[ADDR_W-1:3], 3'b0} :
                       (hsize_d == 3'b100) ? {addr_i[ADDR_W-1:4], 4'b0} :
                       (hsize_d == 3'b101) ? {addr_i[ADDR_W-1:5], 5'b0} :
                       (hsize_d == 3'b110) ? {addr_i[ADDR_W-1:6], 6'b0} :  {addr_i[ADDR_W-1:7], 7'b0};

//HSIZE [2:0] indicates the size of data transfer
//HSIZE in conjunction with HBURST determines the address boundary for wrapping bursts.

//Address With Increase Mode
//Incrementing bursts access sequential locations and the address of each transfer in the burst is an increment of the previous address

assign inc_burst_mode  = (cur_state == ST_BURST) & ((HBURST_o == HBURST_INCR)     | 
                                                    (HBURST_o == HBURST_INCR4)    |
                                                    (HBURST_o == HBURST_INCR8)    |
                                                    (HBURST_o == HBURST_INCR16));

assign wrap_burst_mode = (cur_state == ST_BURST) & ((HBURST_o == HBURST_WRAP4)    |
                                                    (HBURST_o == HBURST_WRAP8)    |
                                                    (HBURST_o == HBURST_WRAP16));

assign inc_burst_en    = inc_burst_mode &
                         ap_done  &
                         (~last_beat);
assign wrap_burst_en   = wrap_burst_mode &
                         ap_done   &
                         (~last_beat);

assign nxt_addr_incr = ((HSIZE_o == 3'b000) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd1 )  : 
                       ((HSIZE_o == 3'b001) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd2 )  :
                       ((HSIZE_o == 3'b010) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd4 )  :
                       ((HSIZE_o == 3'b011) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd8 )  :
                       ((HSIZE_o == 3'b100) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd16)  :
                       ((HSIZE_o == 3'b101) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd32)  :
                       ((HSIZE_o == 3'b110) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd64)  : 
                       ((HSIZE_o == 3'b111) & (cur_state == ST_BURST)) ?  (HADDR_o + 8'd128) : HADDR_o;

//• Wrapping bursts wrap when they cross an address boundary. The address boundary is calculated as the 
//product of the number of beats in a burst and the size of the transfer. The number of beats are controlled by 
//HBURST and the transfer size is controlled by HSIZE.

//Boundary = HSIZE x HBURST 
//Example: HSIZE  = WORD  (4-byte)
//         HBURST = WRAP4 (4-beat)
//      => Boundary = 4 x 4 = 16 (bytes)

//Algorism:                     
//                   Addr_input 
//                        & 
//                 Address Bound 
//                ---------------------
//                   BaseAddress        

//Wrap Address = BaseAddress + AddrBoundary - 1
assign wrap_type  = (wrap_burst_mode & (HBURST_o == HBURST_WRAP4))  ? 4'b0010 :
                    (wrap_burst_mode & (HBURST_o == HBURST_WRAP8))  ? 4'b0100 :
                    (wrap_burst_mode & (HBURST_o == HBURST_WRAP16)) ? 4'b1000 : 4'b0000;

assign addr_bound = ((HSIZE_o == 3'b000) & wrap_burst_mode) ?  (wrap_type << 4'd1)  : 
                    ((HSIZE_o == 3'b001) & wrap_burst_mode) ?  (wrap_type << 4'd2)  :
                    ((HSIZE_o == 3'b010) & wrap_burst_mode) ?  (wrap_type << 4'd3)  :
                    ((HSIZE_o == 3'b011) & wrap_burst_mode) ?  (wrap_type << 4'd4)  :
                    ((HSIZE_o == 3'b100) & wrap_burst_mode) ?  (wrap_type << 4'd5)  :
                    ((HSIZE_o == 3'b101) & wrap_burst_mode) ?  (wrap_type << 4'd6)  :
                    ((HSIZE_o == 3'b110) & wrap_burst_mode) ?  (wrap_type << 4'd7)  : 
                    ((HSIZE_o == 3'b111) & wrap_burst_mode) ?  (wrap_type << 4'd8)  : '0;

assign operand_a  = (wrap_burst_mode & (HBURST_o == HBURST_WRAP4))  ? {{(ADDR_W-1){1'b1}}, 1'b0}:
                    (wrap_burst_mode & (HBURST_o == HBURST_WRAP8))  ? {{(ADDR_W-2){1'b1}}, 2'b0}:
                    (wrap_burst_mode & (HBURST_o == HBURST_WRAP16)) ? {{(ADDR_W-3){1'b1}}, 3'b0}: '0;

assign operand_b =  ((HSIZE_o == 3'b000) & wrap_burst_mode) ?  (operand_a << 4'd1)  : 
                    ((HSIZE_o == 3'b001) & wrap_burst_mode) ?  (operand_a << 4'd2)  :
                    ((HSIZE_o == 3'b010) & wrap_burst_mode) ?  (operand_a << 4'd3)  :
                    ((HSIZE_o == 3'b011) & wrap_burst_mode) ?  (operand_a << 4'd4)  :
                    ((HSIZE_o == 3'b100) & wrap_burst_mode) ?  (operand_a << 4'd5)  :
                    ((HSIZE_o == 3'b101) & wrap_burst_mode) ?  (operand_a << 4'd6)  :
                    ((HSIZE_o == 3'b110) & wrap_burst_mode) ?  (operand_a << 4'd7)  : 
                    ((HSIZE_o == 3'b111) & wrap_burst_mode) ?  (operand_a << 4'd8)  : '0;

assign addr_store = start_transfer ? addr_aligned : haddr_r;
dff_rstn #(ADDR_W) r_haddr_1 (.clk(clk), .rstn(rstn), .d(addr_store), .q(haddr_r));

//assign addr_base       =  haddr_r   &  (addr_bound); 
assign addr_base       =  haddr_r   &  (operand_b); 

assign addr_wrap_point =  addr_base +  (addr_bound - 1'd1);
assign wrap_en         = (nxt_addr_incr >  addr_wrap_point) & 
                         (cur_state == ST_BURST); 

assign nxt_addr_wrap   = wrap_en ? addr_base : nxt_addr_incr;
assign haddr_d         = start_transfer       ? addr_aligned  :
                         wrap_burst_en   ? nxt_addr_wrap :       
                         inc_burst_en    ? nxt_addr_incr : HADDR_o;

dff_rstn #(ADDR_W) r_haddr (.clk(clk), .rstn(rstn), .d(haddr_d), .q(HADDR_o));



endmodule
