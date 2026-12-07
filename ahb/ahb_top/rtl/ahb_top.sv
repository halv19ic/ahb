module ahb_top #(
parameter   DATA_W =32,
parameter   ADDR_W =32,
//Register's paramters
parameter   ADDR_BASE  = 0,
parameter   DEPTH      = 512
)(


//=================================================
//Clock & Reset
input  logic clk,
input  logic rstn,

//=================================================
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
input  logic [DATA_W-1:0]   cmd_wdata_i, 
input  logic                cmd_wdata_vld_i,
output logic                cmd_wdata_ready_o, 
output logic [DATA_W-1:0]   cmd_rdata_o, 
output logic                cmd_rdata_vld_o, 

//=================================================
//Wait Request For AHB Slave
input  logic                wait_req_i
);

    /*AUTOLOGIC*/
    // Beginning of automatic wires (for undeclared instantiated-module outputs)
    logic [ADDR_W-1:0]	HADDR_w;		// From u_ahb_m of ahb_m.v
    logic [2:0]		    HBURST_w;		// From u_ahb_m of ahb_m.v
    logic [3:0]		    HPROT_w;		// From u_ahb_m of ahb_m.v
    logic [DATA_W-1:0]	HRDATA_w;		// From u_ahb_s of ahb_s_top.v
    logic		        HREADYOUT_w;	// From u_ahb_s of ahb_s_top.v
    logic		        HRESP_w;		// From u_ahb_s of ahb_s_top.v
    logic [2:0]		    HSIZE_w;		// From u_ahb_m of ahb_m.v
    logic		        HSMARTLOCK_w;	// From u_ahb_m of ahb_m.v
    logic [1:0]		    HTRANS_w;		// From u_ahb_m of ahb_m.v
    logic [DATA_W-1:0]	HWDATA_w;		// From u_ahb_m of ahb_m.v
    logic		        HWRITE_w;		// From u_ahb_m of ahb_m.v
    logic		        HREADY_i;		// From u_ahb_m of ahb_m.v
    logic		        HSEL_w;		// From u_ahb_m of ahb_m.v
    // End of automatics


assign HSEL_w = 1'b1;
assign HREADY_i = HREADYOUT_w;

    ahb_m #(/*AUTOINSTPARAM*/
	    // Parameters
	    .DATA_W			(DATA_W),
	    .ADDR_W			(ADDR_W))
    u_ahb_m (/*AUTOINST*/
	     .clk			    (clk),
	     .rstn			    (rstn),
	     // AHB Slave Inteface 
	     .HADDR_o			(HADDR_w[ADDR_W-1:0]),
	     .HBURST_o			(HBURST_w[2:0]),
	     .HSIZE_o			(HSIZE_w[2:0]),
	     .HTRANS_o			(HTRANS_w[1:0]),
	     .HPROT_o			(HPROT_w[3:0]),
	     .HSMARTLOCK_o		(HSMARTLOCK_w),
	     .HWRITE_o			(HWRITE_w),
	     .HWDATA_o			(HWDATA_w[DATA_W-1:0]),
	     .HREADY_i			(HREADY_i),
	     .HRDATA_i			(HRDATA_w[DATA_W-1:0]),
	     .HRESP_i			(HRESP_w),
         // Command Interface
	     .cmd_ready_o		(cmd_ready_o),
	     .cmd_wdata_ready_o	(cmd_wdata_ready_o),
	     .cmd_rdata_o		(cmd_rdata_o[DATA_W-1:0]),
	     .cmd_rdata_vld_o	(cmd_rdata_vld_o),
	     .cmd_vld_i			(cmd_vld_i),
	     .cmd_id_i			(cmd_id_i[3:0]),
	     .cmd_burst_i		(cmd_burst_i[2:0]),
	     .cmd_write_i		(cmd_write_i),
	     .cmd_size_i		(cmd_size_i[2:0]),
	     .cmd_prot_i		(cmd_prot_i[3:0]),
	     .cmd_addr_i		(cmd_addr_i[ADDR_W-1:0]),
	     .cmd_busy_i		(cmd_busy_i),
	     .cmd_burst_len_i	(cmd_burst_len_i[9:0]),
	     .cmd_wdata_i		(cmd_wdata_i[DATA_W-1:0]),
	     .cmd_wdata_vld_i	(cmd_wdata_vld_i)
    );

    ahb_s_top #(/*AUTOINSTPARAM*/
		// Parameters
		.ADDR_W			(ADDR_W),
		.DATA_W			(DATA_W),
		.ADDR_BASE		(ADDR_BASE),
		.DEPTH			(DEPTH))
    u_ahb_s (/*AUTOINST*/
	     .clk			    (clk),
	     .rstn			    (rstn),
	     .wait_req_i		(wait_req_i),

         //AHB Master Interface
	     .HRDATA_o			(HRDATA_w[DATA_W-1:0]),
	     .HRESP_o			(HRESP_w),
	     .HREADYOUT_o		(HREADYOUT_w),
	     .HSEL_i			(HSEL_w),
	     .HADDR_i			(HADDR_w[ADDR_W-1:0]),
	     .HWDATA_i			(HWDATA_w[DATA_W-1:0]),
	     .HWRITE_i			(HWRITE_w),
	     .HBURST_i			(HBURST_w[2:0]),
	     .HSIZE_i			(HSIZE_w[2:0]),
	     .HTRANS_i			(HTRANS_w[1:0]),
	     .HPROT_i			(HPROT_w[3:0]),
	     .HSMARTLOCK_i		(HSMARTLOCK_w),
	     .HREADY_i			(HREADY_i));

endmodule

// Local Variables:
// verilog-library-directories: (".")
// verilog-library-extensions: (".v" ".sv")
// verilog-auto-inst-param-value: t
// End:
