`timescale 1ns/1ps

module testbench;

    localparam DATA_W    = 32;
    localparam ADDR_W    = 32;
    localparam WAIT_NUM  = 0;
    localparam ADDR_BASE = 0;
    localparam DEPTH     = 512;

    localparam MAX_CMD   = 32;
    localparam MAX_WDATA = 256;

    localparam logic [2:0] SINGLE = 3'b000;
    localparam logic [2:0] INCR   = 3'b001;
    localparam logic [2:0] WRAP4  = 3'b010;
    localparam logic [2:0] INCR4  = 3'b011;

    logic                clk;
    logic                rstn;

    // Command FIFO -> ahb_top
    logic                cmd_ready_o;
    logic                cmd_vld_i;
    logic [3:0]          cmd_id_i;
    logic [2:0]          burst_i;
    logic                write_i;
    logic [2:0]          size_i;
    logic [3:0]          prot_i;
    logic                busy_i;
    logic [ADDR_W-1:0]   addr_i;
    logic [9:0]          cmd_burst_len_i;

    // Write-data FIFO -> ahb_top
    logic [DATA_W-1:0]   wdata_i;
    logic                cmd_wdata_vld_i;
    logic                cmd_wdata_ready_o;
    logic [DATA_W-1:0]   cmd_rdata_o; 
    logic                cmd_rdata_vld_o; 

    // ============================================================
    // DUT: instantiate TOP (Master + Slave + Register File)
    // ============================================================
    ahb_top #(
        .DATA_W   (DATA_W),
        .ADDR_W   (ADDR_W),
        .WAIT_NUM (WAIT_NUM),
        .ADDR_BASE(ADDR_BASE),
        .DEPTH    (DEPTH)
    ) dut (
        .clk              (clk),
        .rstn             (rstn),
        .cmd_wdata_vld_i  (cmd_wdata_vld_i),
        .cmd_wdata_ready_o(cmd_wdata_ready_o),
        .cmd_rdata_o      (cmd_rdata_o),
        .cmd_rdata_vld_o  (cmd_rdata_vld_o),
        .cmd_ready_o      (cmd_ready_o),
        .cmd_vld_i        (cmd_vld_i),
        .cmd_id_i         (cmd_id_i),
        .burst_i          (burst_i),
        .write_i          (write_i),
        .size_i           (size_i),
        .prot_i           (prot_i),
        .busy_i           (busy_i),
        .addr_i           (addr_i),
        .cmd_burst_len_i  (cmd_burst_len_i),
        .wdata_i          (wdata_i)
    );

    // ============================================================
    // Preloaded FIFO memories (first-word fall-through behavior)
    // ============================================================
    typedef struct packed {
        logic [3:0]        id;
        logic [2:0]        burst;
        logic              write;
        logic [2:0]        size;
        logic [3:0]        prot;
        logic [ADDR_W-1:0] addr;
        logic [9:0]        len;
    } command_t;

    command_t          cmd_fifo  [0:MAX_CMD-1];
    logic [DATA_W-1:0] wdata_fifo[0:MAX_WDATA-1];
    integer cmd_count, wdata_count;
    integer cmd_rd_ptr, wdata_rd_ptr;

    task automatic push_cmd(
        input logic [3:0]          id,
        input logic [2:0]          burst,
        input logic                write,
        input logic [2:0]          size,
        input logic [ADDR_W-1:0]   addr,
        input logic [9:0]          len
    );
        begin
            if (cmd_count >= MAX_CMD) begin
                $display("CMD FIFO preload overflow");
                $finish;
            end
            cmd_fifo[cmd_count] = '{id:id, burst:burst, write:write,
                                     size:size, prot:4'b0011, addr:addr, len:len};
            cmd_count = cmd_count + 1;
        end
    endtask

    task automatic push_wdata(input logic [DATA_W-1:0] data);
        begin
            if (wdata_count >= MAX_WDATA) begin
                $display("WDATA FIFO preload overflow");
                $finish;
            end
            wdata_fifo[wdata_count] = data;
            wdata_count = wdata_count + 1;
        end
    endtask

    // ============================================================
    // Clock + reset; preload BOTH FIFOs before reset deassertion
    // ============================================================
    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rstn                = 1'b0;
        cmd_count           = 0;
        wdata_count         = 0;
        cmd_vld_i           = 1'b0;
        cmd_id_i            = '0;
        burst_i             = '0;
        write_i             = 1'b0;
        size_i              = '0;
        prot_i              = '0;
        busy_i              = 1'b0;
        addr_i              = '0;
        cmd_burst_len_i     = '0;
        wdata_i             = '0;
        cmd_wdata_vld_i     = 1'b0;

        // Commands are preloaded in issuance order.
        // For INCR, len is the total number of beats (NOT last index).
        push_cmd(4'd1, INCR4,  1'b1, 3'b010, 32'h0000_0040, 10'd4);
        push_cmd(4'd2, SINGLE, 1'b1, 3'b010, 32'h0000_0080, 10'd1);
        push_cmd(4'd3, SINGLE, 1'b0, 3'b010, 32'h0000_0080, 10'd1);
        push_cmd(4'd4, INCR,   1'b1, 3'b010, 32'h0000_0100, 10'd5);
        push_cmd(4'd5, WRAP4,  1'b1, 3'b010, 32'h0000_013C, 10'd4);
        push_cmd(4'd6, INCR4,  1'b0, 3'b010, 32'h0000_0040, 10'd4);
        push_cmd(4'd7, INCR,   1'b1, 3'b010, 32'h0000_0200, 10'd3);

        // ONE data item for EACH WRITE beat, in WRITE-command order.
        // ID=1: INCR4 WRITE, 4 beats
        push_wdata(32'hA000_0000);
        push_wdata(32'hA000_0001);
        push_wdata(32'hA000_0002);
        push_wdata(32'hA000_0003);
        // ID=2: SINGLE WRITE, 1 beat
        push_wdata(32'hB000_0000);
        // ID=3: SINGLE READ -- NO write data
        // ID=4: INCR WRITE, 5 beats
        push_wdata(32'hC000_0000);
        push_wdata(32'hC000_0001);
        push_wdata(32'hC000_0002);
        push_wdata(32'hC000_0003);
        push_wdata(32'hC000_0004);
        // ID=5: WRAP4 WRITE, 4 beats
        push_wdata(32'hD000_0000);
        push_wdata(32'hD000_0001);
        push_wdata(32'hD000_0002);
        push_wdata(32'hD000_0003);
        // ID=6: INCR4 READ -- NO write data
        // ID=7: INCR WRITE, 3 beats
        push_wdata(32'hE000_0000);
        push_wdata(32'hE000_0001);
        push_wdata(32'hE000_0002);

        $display("[%0t] PRELOAD: %0d commands, %0d WDATA beats",
                 $time, cmd_count, wdata_count);

        repeat (5) @(posedge clk);
        rstn <= 1'b1;

        // All FIFO entries handed to DUT; allow bus pipeline to drain.
        wait ((cmd_rd_ptr == cmd_count) && (wdata_rd_ptr == wdata_count));
        repeat (80) @(posedge clk);
        $display("[%0t] FINISH: CMD=%0d/%0d WDATA=%0d/%0d",
                 $time, cmd_rd_ptr, cmd_count, wdata_rd_ptr, wdata_count);
        $finish;
    end

    // ============================================================
    // Command FIFO: sampled handshake at posedge, drive via NBA.
    // A stalled FIFO head holds data and VALID across clock edges.
    // ============================================================
    always @(posedge clk) begin : CMD_FIFO_DRIVER
        integer next_ptr;
        if (!rstn) begin
            cmd_rd_ptr       <= 0;
            cmd_vld_i        <= 1'b0;
            cmd_id_i         <= '0;
            burst_i          <= '0;
            write_i          <= 1'b0;
            size_i           <= '0;
            prot_i           <= '0;
            addr_i           <= '0;
            cmd_burst_len_i  <= '0;
        end else begin
            next_ptr = cmd_rd_ptr;
            if (cmd_vld_i && cmd_ready_o) begin
                $display("[%0t] CMD POP   index=%0d id=%0d burst=%03b len=%0d write=%b addr=%08h",
                         $time, cmd_rd_ptr, cmd_id_i, burst_i,
                         cmd_burst_len_i, write_i, addr_i);
                next_ptr = next_ptr + 1;
            end
            cmd_rd_ptr <= next_ptr;
            if (next_ptr < cmd_count) begin
                cmd_vld_i       <= 1'b1;
                cmd_id_i        <= cmd_fifo[next_ptr].id;
                burst_i         <= cmd_fifo[next_ptr].burst;
                write_i         <= cmd_fifo[next_ptr].write;
                size_i          <= cmd_fifo[next_ptr].size;
                prot_i          <= cmd_fifo[next_ptr].prot;
                addr_i          <= cmd_fifo[next_ptr].addr;
                cmd_burst_len_i <= cmd_fifo[next_ptr].len;
            end else begin
                cmd_vld_i <= 1'b0;
            end
        end
    end

    // ============================================================
    // Write-data FIFO: independent of CMD FIFO.
    // Only pops on cmd_wdata_vld_i && cmd_wdata_ready_o.
    // ============================================================
    always @(posedge clk) begin : WDATA_FIFO_DRIVER
        integer next_ptr;
        if (!rstn) begin
            wdata_rd_ptr      <= 0;
            wdata_i          <= '0;
            cmd_wdata_vld_i  <= 1'b0;
        end else begin
            next_ptr = wdata_rd_ptr;
            if (cmd_wdata_vld_i && cmd_wdata_ready_o) begin
                $display("[%0t] DATA POP  index=%0d wdata=%08h",
                         $time, wdata_rd_ptr, wdata_i);
                next_ptr = next_ptr + 1;
            end
            wdata_rd_ptr <= next_ptr;
            if (next_ptr < wdata_count) begin
                cmd_wdata_vld_i <= 1'b1;
                wdata_i         <= wdata_fifo[next_ptr];
            end else begin
                cmd_wdata_vld_i <= 1'b0;
            end
        end
    end

    // ============================================================
    // AHB monitor through TOP's internal interconnect signals.
    // Assumes ahb_top declares haddr/hwrite/htrans/hready/hwdata.
    // This section is observation only; NO manual HREADY drive.
    // ============================================================
    logic              mon_dp_write;
    logic [ADDR_W-1:0] mon_dp_addr;
    always @(posedge clk) begin : AHB_BUS_MONITOR
        if (!rstn) begin
            mon_dp_write <= 1'b0;
            mon_dp_addr  <= '0;
        end else if (dut.hready) begin
            if (mon_dp_write)
                $display("[%0t] AHB WRITE addr=%08h data=%08h resp=%b",
                         $time, mon_dp_addr, dut.hwdata, dut.hresp);
            if (dut.htrans[1])
                $display("[%0t] AHB ADDR  htrans=%02b haddr=%08h hburst=%03b hwrite=%b",
                         $time, dut.htrans, dut.haddr, dut.hburst, dut.hwrite);
            mon_dp_write <= dut.htrans[1] && dut.hwrite;
            mon_dp_addr  <= dut.haddr;
        end
    end

    // Optional VCD: compile with +define+DUMP_VCD when needed.
`ifdef DUMP_VCD
    initial begin
        $dumpfile("tb_ahb_top_fifo.vcd");
        $dumpvars(0, testbench);
    end
`endif

    // Watchdog for a stuck handshake / waiting for FIFO drain.
    initial begin
        repeat (3000) @(posedge clk);
        $display("[%0t] WATCHDOG: CMD=%0d/%0d WDATA=%0d/%0d",
                 $time, cmd_rd_ptr, cmd_count, wdata_rd_ptr, wdata_count);
        $finish;
    end

endmodule

