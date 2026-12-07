module regfile #(
parameter ADDR_W       = 32,
parameter DATA_W       = 32,
parameter DEPTH        = 512,
parameter RO_START_IDX = 200,
parameter RO_END_IDX   = 300
)(
input  logic              clk,
input  logic              rstn,
input  logic [ADDR_W-1:0] reg_addr_i,
input  logic [DATA_W-1:0] reg_wdata_i,
input  logic              reg_wen_i,
input  logic              reg_ren_i,

output logic [DATA_W-1:0] reg_rdata_o,
output logic              reg_vld_o
);

logic [DATA_W-1:0]        mem_d [DEPTH-1:0];
logic [DATA_W-1:0]        mem_r [DEPTH-1:0];
logic [DATA_W-1:0]        rdata;
logic			  ro_hit;
logic			  wr_vld;
logic			  reg_vld_d;

// Write Data
assign ro_hit = (reg_addr_i >= RO_START_IDX) &
                (reg_addr_i <= RO_END_IDX);

assign wr_vld = reg_wen_i & ~ro_hit;
generate
    for (genvar i = 0; i < DEPTH; i++) begin
        assign mem_d[i] = (wr_vld && (reg_addr_i == i))
                        ? reg_wdata_i : mem_r[i];

        always_ff @(posedge clk)
            mem_r[i] <= mem_d[i];
    end
endgenerate

// Read Data
assign rdata = reg_ren_i ? mem_r[reg_addr_i] : reg_rdata_o;
dff_rstn #(ADDR_W) r_rdata (.clk(clk), .rstn(rstn), .d(rdata), .q(reg_rdata_o));

//Read, Write Valid
assign reg_vld_d = wr_vld | reg_ren_i;
dff_rstn #(1) r_vld (.clk(clk), .rstn(rstn), .d(reg_vld_d), .q(reg_vld_o));

endmodule

