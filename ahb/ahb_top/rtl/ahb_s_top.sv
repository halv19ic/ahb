module ahb_s_top #(
parameter ADDR_W     = 32,
parameter DATA_W     = 32,
parameter ADDR_BASE  = 0,
parameter DEPTH      = 512
)(
// Clock & Reset
input  logic                clk,
input  logic                rstn,
input  logic                wait_req_i,

// AHB Slave Interface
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
output logic                HREADYOUT_o
);

// Internal signals: AHB Slave <-> Register File
logic [ADDR_W-1:0] reg_addr;
logic [DATA_W-1:0] reg_wdata;
logic [DATA_W-1:0] reg_rdata;

logic reg_wen;
logic reg_ren;
logic reg_rdata_vld;

// AHB Slave
ahb_s #(
    .ADDR_W    (ADDR_W),
    .DATA_W    (DATA_W),
    .ADDR_BASE (ADDR_BASE)
) u_ahb_s (
    .clk             (clk),
    .rstn            (rstn),
    .wait_req_i      (wait_req_i),
    //Master Interface
    .HSEL_i          (HSEL_i),
    .HADDR_i         (HADDR_i),
    .HWDATA_i        (HWDATA_i),
    .HWRITE_i        (HWRITE_i),
    .HBURST_i        (HBURST_i),
    .HSIZE_i         (HSIZE_i),
    .HTRANS_i        (HTRANS_i),
    .HPROT_i         (HPROT_i),
    .HSMARTLOCK_i    (HSMARTLOCK_i),
    .HREADY_i        (HREADY_i),
    .HRDATA_o        (HRDATA_o),
    .HRESP_o         (HRESP_o),
    .HREADYOUT_o     (HREADYOUT_o),
    //Register Interface
    .reg_addr_o      (reg_addr),
    .reg_wdata_o     (reg_wdata),
    .reg_wen_o       (reg_wen),
    .reg_ren_o       (reg_ren),
    .reg_rdata_i     (reg_rdata),
    .reg_vld_i (reg_rdata_vld)
);

// Register File
regfile #(
    .ADDR_W (ADDR_W),
    .DATA_W (DATA_W),
    .DEPTH  (DEPTH)
) u_regfile (
    .clk            (clk),
    .rstn           (rstn),
    .reg_addr_i     (reg_addr),
    .reg_wdata_i    (reg_wdata),
    .reg_wen_i      (reg_wen),
    .reg_ren_i      (reg_ren),
    .reg_rdata_o    (reg_rdata),
    .reg_vld_o (reg_rdata_vld)
);

endmodule

