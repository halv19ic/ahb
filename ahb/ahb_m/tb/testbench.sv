`timescale 1ns/1ps

module testbench;

    parameter DATA_W     = 32;
    parameter ADDR_W     = 32;
    parameter WAIT_NUM   = 3;
    parameter ADDR_BASE  = 0;
    parameter DEPTH      = 512;
    parameter SIM_CYCLES = 120;

    //===================================
    // Clock / Reset
    //===================================
    logic clk;
    logic rstn;

    //===================================
    // Command Interface
    //===================================
    logic                cmd_ready_o;
    logic                cmd_vld_i;
    logic [3:0]          cmd_id_i;
    logic [2:0]          burst_i;
    logic                write_i;
    logic [2:0]          size_i;
    logic [3:0]          prot_i;
    logic                busy_i;
    logic [ADDR_W-1:0]   addr_i;
    logic [DATA_W-1:0]   wdata_i;

    //===================================
    // DUT: AHB Master + AHB Slave
    //===================================
    ahb_top #(
        .DATA_W    (DATA_W),
        .ADDR_W    (ADDR_W),
        .WAIT_NUM  (WAIT_NUM),
        .ADDR_BASE (ADDR_BASE),
        .DEPTH     (DEPTH)
    ) dut (
        .clk         (clk),
        .rstn        (rstn),
        .cmd_ready_o (cmd_ready_o),
        .cmd_vld_i   (cmd_vld_i),
        .cmd_id_i    (cmd_id_i),
        .burst_i     (burst_i),
        .write_i     (write_i),
        .size_i      (size_i),
        .prot_i      (prot_i),
        .busy_i      (busy_i),
        .addr_i      (addr_i),
        .wdata_i     (wdata_i)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    //===================================
    // FIFO Queue Model (TB only)
    //===================================
    typedef struct packed {
        logic [3:0]          id;
        logic [2:0]          burst;
        logic                write;
        logic [2:0]          size;
        logic [3:0]          prot;
        logic [ADDR_W-1:0]   addr;
        logic [DATA_W-1:0]   wdata;
    } cmd_t;

    cmd_t cmd_fifo[$];
    cmd_t cmd_head;
    cmd_t held_cmd_r;
    cmd_t popped_cmd;

    integer fifo_count;
    integer push_count;
    integer pop_count;

    logic fifo_pop;

    assign cmd_vld_i = (fifo_count != 0);
    assign fifo_pop  = cmd_ready_o & cmd_vld_i;

    // FIFO has a combinational head; valid data remains stable until POP.
    always_comb begin
        cmd_head = held_cmd_r;
        if (fifo_count != 0)
            cmd_head = cmd_fifo[0];
    end

    assign cmd_id_i = cmd_head.id;
    assign burst_i  = cmd_head.burst;
    assign write_i  = cmd_head.write;
    assign size_i   = cmd_head.size;
    assign prot_i   = cmd_head.prot;
    assign addr_i   = cmd_head.addr;
    assign wdata_i  = cmd_head.wdata;

    // FIFO advances after the DUT samples the current head at posedge.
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

            $display("[%0t] FIFO POP | ID=%0d BURST=%03b ADDR=%08h REMAIN=%0d",
                     $time, popped_cmd.id, popped_cmd.burst,
                     popped_cmd.addr, fifo_count);
        end
    end

    //===================================
    // FIFO PUSH TASK
    //===================================
    task automatic push_cmd(
        input logic [3:0]        id,
        input logic [2:0]        burst,
        input logic              write,
        input logic [2:0]        size,
        input logic [ADDR_W-1:0] addr,
        input logic [DATA_W-1:0] wdata
    );
        cmd_t item;
        item.id    = id;
        item.burst = burst;
        item.write = write;
        item.size  = size;
        item.prot  = 4'b0011;
        item.addr  = addr;
        item.wdata = wdata;

        cmd_fifo.push_back(item);
        fifo_count = fifo_count + 1;
        push_count = push_count + 1;

        $display("[%0t] FIFO PUSH | ID=%0d BURST=%03b ADDR=%08h",
                 $time, id, burst, addr);
    endtask

    //===================================
    // TEST SEQUENCE: Edit push_cmd here
    //===================================
    initial begin : command_sequence
        rstn       <= 1'b0;
        fifo_count  = 0;
        push_count  = 0;

        // push_cmd(ID, HBURST, HWRITE, HSIZE, HADDR, HWDATA)
        push_cmd(4'd1, 3'b000, 1'b1, 3'b010, 32'h0000_0010, 32'h1111_1111); // SINGLE1
        push_cmd(4'd2, 3'b000, 1'b1, 3'b010, 32'h0000_0020, 32'h2222_2222); // SINGLE2
        push_cmd(4'd3, 3'b011, 1'b1, 3'b010, 32'h0000_0040, 32'h3333_3333); // INCR4
        push_cmd(4'd4, 3'b000, 1'b1, 3'b010, 32'h0000_0050, 32'h4444_4444); // SINGLE3

        repeat (4) @(posedge clk);
        rstn <= 1'b1;

        repeat (SIM_CYCLES) @(posedge clk);
        #1ps;
        $display("\n========== FIFO SUMMARY ==========");
        $display("PUSH=%0d POP=%0d REMAIN=%0d", push_count, pop_count, fifo_count);
        $finish;
    end

    //===================================
    // Dynamic BUSY stimulus (not part of FIFO)
    // For INCR4 at 0x40:
    //   NONSEQ 0x40 -> SEQ 0x44 -> BUSY 0x48
    //   -> BUSY 0x48 -> SEQ 0x48 -> SEQ 0x4C
    // Wait states stretch phases; BUSY never consumes a burst beat.
    //===================================
    initial begin : busy_sequence
        busy_i <= 1'b0;
        wait (rstn === 1'b1);

        // Beat 2 of INCR4 is on the address bus.
        wait (dut.hburst === 3'b011 &&
              dut.htrans === 2'b11  &&
              dut.haddr  === 32'h0000_0048);

        // Drive between rising edges to avoid racing the DUT's sampling.
        @(posedge clk);
        busy_i <= 1'b1;
        $display("[%0t] TB BUSY REQUEST = 1 (after INCR4 beat 2)", $time);

        // Wait for the master to actually issue BUSY.
        wait (dut.htrans === 2'b01 && dut.hburst === 3'b011);
        $display("[%0t] TB OBSERVED HTRANS=BUSY HADDR=%08h", $time, dut.haddr);

        // Keep request through the first accepted BUSY address phase;
        // the master will present one more BUSY phase.
        @(posedge clk);
        while (!(dut.hready === 1'b1 && dut.htrans === 2'b01))
            @(posedge clk);

        // Release before the following sampling edge; master resumes SEQ.
        @(posedge clk);
        busy_i <= 1'b0;
        $display("[%0t] TB BUSY REQUEST = 0 (resume INCR4)", $time);
    end

    //===================================
    // Console monitor only: no checker/fatal
    //===================================
    initial begin
        $display("TIME | READY VALID ID BUSY_REQ | STATE HTRANS HBURST HADDR BCNT HREADY");
        $monitor("%0t | %b %b %0d %b | %02b %02b %03b %08h %0d %b",
                 $time, cmd_ready_o, cmd_vld_i, cmd_id_i, busy_i,
                 dut.u_ahb_m.cur_state, dut.htrans, dut.hburst,
                 dut.haddr, dut.u_ahb_m.bcnt_r, dut.hready);
    end

endmodule

