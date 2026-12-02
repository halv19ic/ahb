`timescale 1ns/1ps

module testbench;

    parameter DATA_W     = 32;
    parameter ADDR_W     = 32;
    parameter WAIT_NUM   = 0;       // Start with 0 to isolate INCR length
    parameter ADDR_BASE  = 0;
    parameter DEPTH      = 512;
    parameter SIM_CYCLES = 250;

    localparam logic [2:0] SINGLE = 3'b000;
    localparam logic [2:0] INCR   = 3'b001; // Undefined-length AHB burst
    localparam logic [2:0] INCR4  = 3'b011;

    logic              clk;
    logic              rstn;

    // User command interface
    logic              cmd_ready_o;
    logic              cmd_vld_i;
    logic [3:0]        cmd_id_i;
    logic [2:0]        burst_i;
    logic              write_i;
    logic [2:0]        size_i;
    logic [3:0]        prot_i;
    logic              busy_i;
    logic [ADDR_W-1:0] addr_i;
    logic [9:0]        cmd_burst_len_i;
    logic [DATA_W-1:0] wdata_i;

    // AHB Master + AHB Slave
    ahb_top #(
        .DATA_W    (DATA_W),
        .ADDR_W    (ADDR_W),
        .WAIT_NUM  (WAIT_NUM),
        .ADDR_BASE (ADDR_BASE),
        .DEPTH     (DEPTH)
    ) dut (
        .clk             (clk),
        .rstn            (rstn),
        .cmd_ready_o     (cmd_ready_o),
        .cmd_vld_i       (cmd_vld_i),
        .cmd_id_i        (cmd_id_i),
        .burst_i         (burst_i),
        .write_i         (write_i),
        .size_i          (size_i),
        .prot_i          (prot_i),
        .busy_i          (busy_i),
        .addr_i          (addr_i),
        .cmd_burst_len_i (cmd_burst_len_i),
        .wdata_i         (wdata_i)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    //============================================================
    // FIFO model (testbench only)
    //============================================================
    typedef struct packed {
        logic [3:0]        id;
        logic [2:0]        burst;
        logic [9:0]        len;
        logic              write;
        logic [2:0]        size;
        logic [3:0]        prot;
        logic [ADDR_W-1:0] addr;
        logic [DATA_W-1:0] wdata;
    } cmd_t;

    cmd_t cmd_fifo[$];
    cmd_t cmd_head;
    cmd_t held_cmd_r;
    cmd_t popped_cmd;

    integer fifo_count;
    integer push_count;
    integer pop_count;
    integer ap_count;
    integer burst_beat;

    logic fifo_pop;

    assign cmd_vld_i = (fifo_count != 0);
    assign fifo_pop  = cmd_ready_o & cmd_vld_i;

    always_comb begin
        cmd_head = held_cmd_r;
        if (fifo_count != 0)
            cmd_head = cmd_fifo[0];
    end

    assign cmd_id_i        = cmd_head.id;
    assign burst_i         = cmd_head.burst;
    assign cmd_burst_len_i = cmd_head.len;
    assign write_i         = cmd_head.write;
    assign size_i          = cmd_head.size;
    assign prot_i          = cmd_head.prot;
    assign addr_i          = cmd_head.addr;
    assign wdata_i         = cmd_head.wdata;

    // Pop just AFTER sampling posedge, so DUT samples old FIFO head.
    always @(posedge clk) begin
        if (!rstn) begin
            held_cmd_r <= '0;
            pop_count  <= 0;
        end
        else if (fifo_pop) begin
            #1ps;
            popped_cmd = cmd_fifo.pop_front();
            held_cmd_r <= popped_cmd;
            fifo_count = fifo_count - 1;
            pop_count  <= pop_count + 1;

            $display("[%0t] FIFO POP  ID=%0d HBURST=%03b LEN=%0d ADDR=%08h REMAIN=%0d",
                     $time, popped_cmd.id, popped_cmd.burst,
                     popped_cmd.len, popped_cmd.addr, fifo_count);
        end
    end

    // LEN is the NUMBER OF DATA BEATS (not last beat index).
    task automatic push_cmd(
        input logic [3:0]        id,
        input logic [2:0]        burst,
        input logic [9:0]        len,
        input logic              write,
        input logic [2:0]        size,
        input logic [ADDR_W-1:0] addr,
        input logic [DATA_W-1:0] wdata
    );
        cmd_t item;
        item.id    = id;
        item.burst = burst;
        item.len   = len;
        item.write = write;
        item.size  = size;
        item.prot  = 4'b0011;
        item.addr  = addr;
        item.wdata = wdata;

        cmd_fifo.push_back(item);
        fifo_count = fifo_count + 1;
        push_count = push_count + 1;

        $display("[%0t] FIFO PUSH ID=%0d HBURST=%03b LEN=%0d ADDR=%08h",
                 $time, id, burst, len, addr);
    endtask

    //============================================================
    // MANUAL TEST SEQUENCE: EDIT push_cmd() HERE
    //============================================================
    initial begin
        rstn       <= 1'b0;
        busy_i     <= 1'b0; // No BUSY while testing INCR length
        fifo_count  = 0;
        push_count  = 0;

        // push_cmd(ID, HBURST, NUMBER_OF_BEATS, HWRITE, HSIZE, HADDR, HWDATA);
        // Expected: NONSEQ 0x40, SEQ 0x44, 0x48, 0x4C, 0x50
        push_cmd(4'd1, INCR,   10'd5, 1'b1, 3'b010, 32'h0000_0040, 32'h1111_1111);

        // Immediately following INCR5: new NONSEQ 0x80, SEQ 0x84, 0x88
        push_cmd(4'd2, INCR,   10'd3, 1'b1, 3'b010, 32'h0000_0080, 32'h2222_2222);

        // Boundary: INCR3 -> SINGLE (no IDLE if FIFO continuously supplies commands)
        push_cmd(4'd3, SINGLE, 10'd1, 1'b1, 3'b010, 32'h0000_00C0, 32'h3333_3333);

        // Corner case: INCR of only one beat
        push_cmd(4'd4, INCR,   10'd1, 1'b1, 3'b010, 32'h0000_0100, 32'h4444_4444);

        // Ensure fixed-length bursts still work after INCR
        push_cmd(4'd5, INCR4,  10'd4, 1'b1, 3'b010, 32'h0000_0140, 32'h5555_5555);
        push_cmd(4'd6, SINGLE, 10'd1, 1'b1, 3'b010, 32'h0000_0180, 32'h6666_6666);

        // Optional stress test: use +LONG_INCR when running simulation.
        // A 5-bit beat counter cannot represent beat index 39!
        if ($test$plusargs("LONG_INCR")) begin
            push_cmd(4'd7, INCR,   10'd40, 1'b1, 3'b010, 32'h0000_0200, 32'h7777_7777);
            push_cmd(4'd8, SINGLE, 10'd1, 1'b1, 3'b010, 32'h0000_0300, 32'h8888_8888);
        end

        repeat (4) @(posedge clk);
        rstn <= 1'b1;

        repeat (SIM_CYCLES) @(posedge clk);
        #1ps;
        $display("\n========== TEST SUMMARY (NO CHECKER) ==========");
        $display("FIFO PUSH=%0d POP=%0d REMAIN=%0d AHB ACCEPTED AP=%0d",
                 push_count, pop_count, fifo_count, ap_count);
        $finish;
    end

    //============================================================
    // Passive log only: counts accepted AHB address phases.
    // HREADY=0 -> no beat counted. HTRANS=BUSY/IDLE -> no beat counted.
    //============================================================
    always @(posedge clk) begin
        if (!rstn) begin
            ap_count   = 0;
            burst_beat = 0;
        end
        else if (dut.hready === 1'b1) begin
            if (dut.htrans === 2'b10) begin
                burst_beat = 1;
                ap_count = ap_count + 1;
                $display("[%0t] AHB NONSEQ | BURST=%03b ADDR=%08h BEAT=%0d TOTAL_AP=%0d",
                         $time, dut.hburst, dut.haddr, burst_beat, ap_count);
            end
            else if (dut.htrans === 2'b11) begin
                burst_beat = burst_beat + 1;
                ap_count = ap_count + 1;
                $display("[%0t] AHB SEQ    | BURST=%03b ADDR=%08h BEAT=%0d TOTAL_AP=%0d",
                         $time, dut.hburst, dut.haddr, burst_beat, ap_count);
            end
            else if (dut.htrans === 2'b01) begin
                $display("[%0t] AHB BUSY   | BURST=%03b ADDR=%08h", $time, dut.hburst, dut.haddr);
            end
        end
    end

endmodule

