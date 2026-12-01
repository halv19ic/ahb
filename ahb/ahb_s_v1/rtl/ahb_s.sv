module ahb_s #(
    parameter ADDR_W     = 32,
    parameter DATA_W     = 32,
    parameter ADDR_BASE  = 0
)(

// Clock & Reset Signal
input  logic                clk,
input  logic                rstn,
input  logic                wait_req_i,

input  logic                HSEL_i,
input  logic [ADDR_W-1:0]   HADDR_i,
input  logic [DATA_W-1:0]   HWDATA_i,
input  logic                HWRITE_i,
input  logic [2:0]          HBURST_i,
input  logic [2:0]          HSIZE_i,
input  logic [1:0]          HTRANS_i,
input  logic [3:0]          HPROT_i,
input  logic                HSMARTLOCK_i,
input  logic                HREADY_i,
output logic [DATA_W-1:0]   HRDATA_o,
output logic                HRESP_o,
output logic                HREADYOUT_o,

// Register Interface
output logic [ADDR_W-1:0]   reg_addr_o,
output logic [DATA_W-1:0]   reg_wdata_o,
output logic                reg_wen_o,
output logic                reg_ren_o,
input  logic [DATA_W-1:0]   reg_rdata_i,
input  logic                reg_vld_i
);

//This Param to check HSIZE valid
localparam MAX_HSIZE = $clog2(DATA_W / 8);

// Internal Logic Declared
logic                       ap_done;
logic                       dp_done;
logic                       dp_vld_d;
logic                       dp_vld;

// Control Signals
logic [ADDR_W-1:0]          haddr_d;
logic                       hwrite_d;
logic [2:0]                 hsize_d;
logic [1:0]                 htrans_d;
logic [ADDR_W-1:0]          haddr_r;
logic [ADDR_W-1:0]          reg_addr;
logic                       hwrite_r;
logic [2:0]                 hsize_r;
logic [1:0]                 htrans_r;
logic                       err_vld;
logic                       hreadyout_d;

logic                       rd_en;
logic                       wr_en;
logic                       wr_sent_d;
logic                       wr_sent_r;
logic                       re_sent_d;
logic                       re_sent_r;
logic [DATA_W-1:0]          rdata;
logic [DATA_W-1:0]          reg_wdata;
logic [2:0]                 wr_cnt_d;
logic [2:0]                 wr_cnt_r;

//Error
logic                       addr_range_err;
logic                       addr_size_err; 
logic                       addr_err_d; 
logic                       addr_err_r; 
logic                       addr_err; 
logic                       addr_aligned_err; 
logic                       wr_err; 
//Response 
logic                       hresp;
logic                       hresp_err_sec;
logic                       hresp_err_sec_r;

logic                       wait_vld;

//========================================
// Address Phase Done 
assign ap_done = HREADY_i    &
                 HTRANS_i[1] &
                 HSEL_i;
// Data Phase Valid
assign dp_vld_d = HREADY_i ? ap_done : dp_vld;
dff_rstn #(1) r_dp_vld (.clk(clk), .rstn(rstn), .d(dp_vld_d), .q(dp_vld));
// Data Phase Valid
assign dp_done = dp_vld & HREADY_i;

// Update Control Signasl - New Transfer
assign hwrite_d = ap_done ? HWRITE_i : hwrite_r;
assign hsize_d  = ap_done ? HSIZE_i  : hsize_r;
assign htrans_d = ap_done ? HTRANS_i : htrans_r;

dff_rstn #(1) r_hwr (.clk(clk), .rstn(rstn), .d(hwrite_d), .q(hwrite_r));
dff_rstn #(3) r_hsz (.clk(clk), .rstn(rstn), .d(hsize_d), .q(hsize_r));
dff_rstn #(2) r_htrans (.clk(clk), .rstn(rstn), .d(htrans_d), .q(htrans_r));

//========================================
//Address
assign haddr_d  = ap_done ? HADDR_i  : haddr_r;
dff_rstn #(ADDR_W) r_haddr (.clk(clk), .rstn(rstn), .d(haddr_d), .q(haddr_r));

assign reg_addr = (wr_en | rd_en) ? haddr_r : reg_addr_o;
dff_rstn #(ADDR_W) r_reg_addr (.clk(clk), .rstn(rstn), .d(reg_addr), .q(reg_addr_o));

// Address Check 
assign addr_range_err   =  ((HADDR_i<ADDR_BASE) || (HADDR_i >= (ADDR_BASE + 1024)));
assign addr_size_err    =  (HSIZE_i > MAX_HSIZE); 
assign addr_aligned_err = |(HADDR_i & ((ADDR_W'(1) << HSIZE_i) - 1'b1));

//Address Error
assign addr_err =   addr_range_err ||
                    addr_size_err  ||
                    addr_aligned_err;

assign addr_err_d = ap_done ? addr_err : addr_err_r;
dff_rstn #(1) r_addr_err (.clk(clk), .rstn(rstn), .d(addr_err_d), .q(addr_err_r));

//========================================
//Wait State Logic
assign wait_vld = dp_vld_d & wait_req_i;

//========================================
//Write Data

assign wr_sent_d = dp_done ? 1'b0 :
                    wr_en   ? 1'b1 : wr_sent_r; 
dff_rstn #(1) r_wr_sent (.clk(clk), .rstn(rstn), .d(wr_sent_d), .q(wr_sent_r));

assign wr_en     = hwrite_r    &
                   ~addr_err_r &
                  (~wait_vld)  & 
                   dp_vld      &
                  ~(wr_sent_r);
dff_rstn #(1) r_wen (.clk(clk), .rstn(rstn), .d(wr_en), .q(reg_wen_o));

assign reg_wdata = wr_en ? HWDATA_i : reg_wdata_o;
dff #(DATA_W) r_wdata (.clk(clk), .d(reg_wdata), .q(reg_wdata_o));

//========================================
//Read Data
assign rd_en = ~hwrite_r          &
               (~addr_err_r)      &
               (~wait_vld)        & 
                dp_vld            &
               (~re_sent_r);

assign re_sent_d = HREADY_i ? 1'b0 : 
                     rd_en  ? 1'b1 : re_sent_r;
dff_rstn #(1) r_re_pending (.clk(clk), .rstn(rstn), .d(re_sent_d), .q(re_sent_r));
dff_rstn #(1) r_ren (.clk(clk), .rstn(rstn), .d(rd_en), .q(reg_ren_o));

assign rdata = err_vld ? '0 : reg_rdata_i;
dff_rstn #(DATA_W) r_rdata (.clk(clk), .rstn(rstn), .d(rdata), .q(HRDATA_o));

//========================================
//hresponse
assign wr_cnt_d = dp_done   ? '0 :
                  wr_sent_r ? (wr_cnt_r + 1'b1) : wr_cnt_r;
dff_rstn #(3) r_wr_cnt (.clk(clk), .rstn(rstn), .d(wr_cnt_d), .q(wr_cnt_r));

assign wr_err  = (wr_cnt_r == 3'd4);

assign err_vld = (dp_vld_d              &
                 (~wait_vld)            & 
                 (addr_err_d  | wr_err) & 
                 ~(hresp_err_sec_r))        | hresp_err_sec;
dff_rstn #(1) r_resp_0 (.clk(clk), .rstn(rstn), .d(err_vld), .q(HRESP_o));

assign hresp_err_sec  = HRESP_o & (~HREADY_i);
dff_rstn #(1) r_resp_sec (.clk(clk), .rstn(rstn), .d(hresp_err_sec), .q(hresp_err_sec_r));

//========================================
//hreadyout
assign hreadyout_d = (~dp_vld_d)                ? 1'b1 :
                     hresp_err_sec              ? 1'b1 :
                     addr_err_d & (~HRESP_o)    ? 1'b0 :
                     wait_vld                   ? 1'b0 : reg_vld_i;  
dff_rstn #(1) r_hrdo (.clk(clk), .rstn(rstn), .d(hreadyout_d), .q(HREADYOUT_o));
//HBURST - checking the order sequence

endmodule

