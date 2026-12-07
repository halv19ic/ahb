`timescale 1ns/1ps

module testbench;

    localparam int DATA_W = 32;
    localparam int ADDR_W = 32;
    localparam int DEPTH  = 512;
    localparam int BURST_BEATS = 4;
    localparam logic [ADDR_W-1:0] TEST_ADDR = 32'h0000_0040;

    logic clk;
    logic rstn;

    // User command channel
    logic                 cmd_ready_o;
    logic                 cmd_vld_i;
    logic [3:0]           cmd_id_i;
    logic [2:0]           cmd_burst_i;
    logic                 cmd_write_i;
    logic [2:0]           cmd_size_i;
    logic [3:0]           cmd_prot_i;
    logic [ADDR_W-1:0]    cmd_addr_i;
    logic                 cmd_busy_i;
    logic [9:0]           cmd_burst_len_i;

    // User write-data channel
    logic [DATA_W-1:0]    cmd_wdata_i;
    logic                 cmd_wdata_vld_i;
    logic                 cmd_wdata_ready_o;

    // User read-data channel
    logic [DATA_W-1:0]    cmd_rdata_o;
    logic                 cmd_rdata_vld_o;

    logic                 wait_req_i;

    // ==========================================================
    // DUT: exactly the ahb_top interface from the question
    // ==========================================================
    ahb_top #(
        .DATA_W    (DATA_W),
        .ADDR_W    (ADDR_W),
        .ADDR_BASE (0),
        .DEPTH     (DEPTH)
    ) dut (
        .clk                (clk),
        .rstn               (rstn),
        .cmd_ready_o        (cmd_ready_o),
        .cmd_vld_i          (cmd_vld_i),
        .cmd_id_i           (cmd_id_i),
        .cmd_burst_i        (cmd_burst_i),
        .cmd_write_i        (cmd_write_i),
        .cmd_size_i         (cmd_size_i),
        .cmd_prot_i         (cmd_prot_i),
        .cmd_addr_i         (cmd_addr_i),
        .cmd_busy_i         (cmd_busy_i),
        .cmd_burst_len_i    (cmd_burst_len_i),
        .cmd_wdata_i        (cmd_wdata_i),
        .cmd_wdata_vld_i    (cmd_wdata_vld_i),
        .cmd_wdata_ready_o  (cmd_wdata_ready_o),
        .cmd_rdata_o        (cmd_rdata_o),
        .cmd_rdata_vld_o    (cmd_rdata_vld_o),
        .wait_req_i         (wait_req_i)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ==========================================================
    // Preloaded FIFO models (simple arrays + read pointers)
    // ==========================================================
    typedef struct packed {
        logic [3:0]        id;
        logic [2:0]        burst;
        logic              write;
        logic [2:0]        size;
        logic [3:0]        prot;
        logic [ADDR_W-1:0] addr;
        logic [9:0]        len;
    } cmd_t;

    cmd_t               cmd_fifo   [0:1];
    logic [DATA_W-1:0]  wdata_fifo [0:BURST_BEATS-1];
    integer cmd_count, wdata_count;
    integer cmd_rd_ptr, wdata_rd_ptr;
    integer next_cmd_ptr, next_wdata_ptr;

    logic write_done;
    logic read_done;

    task automatic push_cmd(
        input logic [3:0]        id,
        input logic [2:0]        burst,
        input logic              write,
        input logic [2:0]        size,
        input logic [ADDR_W-1:0] addr,
        input logic [9:0]        len
    );
        begin
            cmd_fifo[cmd_count].id    = id;
            cmd_fifo[cmd_count].burst = burst;
            cmd_fifo[cmd_count].write = write;
            cmd_fifo[cmd_count].size  = size;
            cmd_fifo[cmd_count].prot  = 4'b0011;
            cmd_fifo[cmd_count].addr  = addr;
            cmd_fifo[cmd_count].len   = len;
            cmd_count = cmd_count + 1;
        end
    endtask

    task automatic push_wdata(input logic [DATA_W-1:0] data);
        begin
            wdata_fifo[wdata_count] = data;
            wdata_count = wdata_count + 1;
        end
    endtask

    // ==========================================================
    // Test sequence: preload WRITE INCR4, READ INCR4, and 4 data
    // READ command is released only after the final WRITE data
    // phase has completed, not when WRITE command leaves FIFO.
    // ==========================================================
    initial begin
        rstn = 1'b0;
        wait_req_i = 1'b0;
        cmd_busy_i = 1'b0;

        cmd_vld_i = 1'b0;
        cmd_id_i = '0;
        cmd_burst_i = '0;
        cmd_write_i = 1'b0;
        cmd_size_i = '0;
        cmd_prot_i = '0;
        cmd_addr_i = '0;
        cmd_burst_len_i = '0;
        cmd_wdata_vld_i = 1'b0;
        cmd_wdata_i = '0;

        cmd_count = 0;
        wdata_count = 0;

        // WRITE 4 words starting at 0x40
        push_cmd(4'd1, 3'b011, 1'b1, 3'b010, TEST_ADDR, 10'd4);
        // READ the exact same 4 words
        push_cmd(4'd2, 3'b011, 1'b0, 3'b010, TEST_ADDR, 10'd4);

        push_wdata(32'h1111_AAAA);
        push_wdata(32'h2222_BBBB);
        push_wdata(32'h3333_CCCC);
        push_wdata(32'h4444_DDDD);

        $display("[%0t] FIFO PRELOADED: %0d commands, %0d WDATA beats",
                 $time, cmd_count, wdata_count);

        repeat (5) @(posedge clk);
        rstn <= 1'b1;
    end

    // ==========================================================
    // Command FIFO driver: inputs driven at posedge with NBA.
    // Advance only if old VALID && READY was sampled at edge.
    // ==========================================================
    always @(posedge clk) begin
        if (!rstn) begin
            cmd_rd_ptr      <= 0;
            cmd_vld_i       <= 1'b0;
            cmd_id_i        <= '0;
            cmd_burst_i     <= '0;
            cmd_write_i     <= 1'b0;
            cmd_size_i      <= '0;
            cmd_prot_i      <= '0;
            cmd_addr_i      <= '0;
            cmd_burst_len_i <= '0;
        end else begin
            next_cmd_ptr = cmd_rd_ptr;
            if (cmd_vld_i && cmd_ready_o) begin
                $display("[%0t] CMD POP: id=%0d, %s, addr=%08h, burst=%03b, len=%0d",
                         $time, cmd_id_i,
                         cmd_write_i ? "WRITE" : "READ ",
                         cmd_addr_i, cmd_burst_i, cmd_burst_len_i);
                next_cmd_ptr = cmd_rd_ptr + 1;
                cmd_rd_ptr <= next_cmd_ptr;
            end

            // The read command was preloaded, but is deliberately
            // withheld until the write's final data phase completes.
            if ((next_cmd_ptr < cmd_count) &&
                ((next_cmd_ptr == 0) || write_done)) begin
                cmd_vld_i       <= 1'b1;
                cmd_id_i        <= cmd_fifo[next_cmd_ptr].id;
                cmd_burst_i     <= cmd_fifo[next_cmd_ptr].burst;
                cmd_write_i     <= cmd_fifo[next_cmd_ptr].write;
                cmd_size_i      <= cmd_fifo[next_cmd_ptr].size;
                cmd_prot_i      <= cmd_fifo[next_cmd_ptr].prot;
                cmd_addr_i      <= cmd_fifo[next_cmd_ptr].addr;
                cmd_burst_len_i <= cmd_fifo[next_cmd_ptr].len;
            end else begin
                cmd_vld_i <= 1'b0;
            end
        end
    end

    // ==========================================================
    // WDATA FIFO driver: independent VALID/READY handshake
    // ==========================================================
    always @(posedge clk) begin
        if (!rstn) begin
            wdata_rd_ptr   <= 0;
            cmd_wdata_i    <= '0;
            cmd_wdata_vld_i <= 1'b0;
        end else begin
            next_wdata_ptr = wdata_rd_ptr;
            if (cmd_wdata_vld_i && cmd_wdata_ready_o) begin
                $display("[%0t] WDATA POP: index=%0d, data=%08h",
                         $time, wdata_rd_ptr, cmd_wdata_i);
                next_wdata_ptr = wdata_rd_ptr + 1;
                wdata_rd_ptr <= next_wdata_ptr;
            end

            if (next_wdata_ptr < wdata_count) begin
                cmd_wdata_vld_i <= 1'b1;
                cmd_wdata_i <= wdata_fifo[next_wdata_ptr];
            end else begin
                cmd_wdata_vld_i <= 1'b0;
            end
        end
    end

    // ==========================================================
    // AHB monitor: AHB address and data phases are pipelined.
    // A read/write data phase completes when HREADY_i is HIGH.
    // ==========================================================
    logic              dp_valid_r;
    logic              dp_write_r;
    logic [ADDR_W-1:0] dp_addr_r;
    integer            wr_beat_count, rd_beat_count;
    integer            error_count;

    always @(posedge clk) begin
        if (!rstn) begin
            dp_valid_r     <= 1'b0;
            dp_write_r     <= 1'b0;
            dp_addr_r      <= '0;
            wr_beat_count  <= 0;
            rd_beat_count  <= 0;
            error_count    <= 0;
            write_done     <= 1'b0;
            read_done      <= 1'b0;
        end else begin
            if (cmd_rdata_vld_o)
                $display("[%0t] USER READ: cmd_rdata_o=%08h", $time, cmd_rdata_o);

            if (dut.HREADY_i) begin
                // Complete the PREVIOUS accepted address phase's data.
                if (dp_valid_r) begin
                    if (dut.HRESP_w) begin
                        $display("[%0t] AHB ERROR at data addr=%08h", $time, dp_addr_r);
                        error_count <= error_count + 1;
                    end else if (dp_write_r) begin
                        $display("[%0t] AHB WRITE DP: addr=%08h, data=%08h",
                                 $time, dp_addr_r, dut.HWDATA_w);
                        if (wr_beat_count < BURST_BEATS &&
                            dut.HWDATA_w !== wdata_fifo[wr_beat_count]) begin
                            $display("  MISMATCH WRITE beat %0d: expected=%08h",
                                     wr_beat_count, wdata_fifo[wr_beat_count]);
                            error_count <= error_count + 1;
                        end
                        if (wr_beat_count < BURST_BEATS &&
                            dp_addr_r !== (TEST_ADDR + ADDR_W'(4*wr_beat_count))) begin
                            $display("  WRONG WRITE ADDRESS: expected=%08h",
                                     TEST_ADDR + ADDR_W'(4*wr_beat_count));
                            error_count <= error_count + 1;
                        end
                        wr_beat_count <= wr_beat_count + 1;
                        if (wr_beat_count == BURST_BEATS-1)
                            write_done <= 1'b1;
                    end else begin
                        $display("[%0t] AHB READ  DP: addr=%08h, data=%08h",
                                 $time, dp_addr_r, dut.HRDATA_w);
                        if (rd_beat_count < BURST_BEATS &&
                            dut.HRDATA_w !== wdata_fifo[rd_beat_count]) begin
                            $display("  MISMATCH READ beat %0d: expected=%08h",
                                     rd_beat_count, wdata_fifo[rd_beat_count]);
                            error_count <= error_count + 1;
                        end
                        if (rd_beat_count < BURST_BEATS &&
                            dp_addr_r !== (TEST_ADDR + ADDR_W'(4*rd_beat_count))) begin
                            $display("  WRONG READ ADDRESS: expected=%08h",
                                     TEST_ADDR + ADDR_W'(4*rd_beat_count));
                            error_count <= error_count + 1;
                        end
                        rd_beat_count <= rd_beat_count + 1;
                        if (rd_beat_count == BURST_BEATS-1)
                            read_done <= 1'b1;
                    end
                end

                // Capture CURRENT accepted address phase for next DP.
                dp_valid_r <= dut.HTRANS_w[1];
                dp_write_r <= dut.HWRITE_w;
                dp_addr_r  <= dut.HADDR_w;
                if (dut.HTRANS_w[1]) begin
                    $display("[%0t] AHB ADDR: %s, addr=%08h, trans=%02b",
                             $time, dut.HWRITE_w ? "WRITE" : "READ ",
                             dut.HADDR_w, dut.HTRANS_w);
                end
            end
        end
    end

    // ==========================================================
    // Stop after 4 read beats (or report timeout)
    // ==========================================================
    initial begin
        wait (read_done == 1'b1);
        repeat (5) @(posedge clk);
        $display("\n=== BASIC WRITE/READ TEST COMPLETE ===");
        $display("WRITE beats=%0d, READ beats=%0d, mismatches/errors=%0d",
                 wr_beat_count, rd_beat_count, error_count);
        if ((wr_beat_count == BURST_BEATS) &&
            (rd_beat_count == BURST_BEATS) && (error_count == 0))
            $display("BASIC TEST RESULT: PASS");
        else
            $display("BASIC TEST RESULT: FAIL");
        $finish;
    end

    initial begin
        repeat (1500) @(posedge clk);
        $display("\n=== TEST TIMEOUT ===");
        $display("WRITE beats=%0d, READ beats=%0d, cmd_ptr=%0d, data_ptr=%0d",
                 wr_beat_count, rd_beat_count, cmd_rd_ptr, wdata_rd_ptr);
        $finish;
    end

endmodule

