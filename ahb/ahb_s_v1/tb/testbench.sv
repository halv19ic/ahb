`timescale 1ns/1ps

module testbench;

    parameter ADDR_W    = 32;
    parameter DATA_W    = 32;
    parameter ADDR_BASE = 0;
    parameter DEPTH     = 512;

    localparam [1:0] IDLE   = 2'b00;
    localparam [1:0] NONSEQ = 2'b10;
    localparam [1:0] SEQ    = 2'b11;

    logic clk, rstn;
    logic wait_req_i;
    logic hsel_i;
    logic [ADDR_W-1:0] haddr_i;
    logic [DATA_W-1:0] hwdata_i;
    logic hwrite_i;
    logic [2:0] hburst_i, hsize_i;
    logic [1:0] htrans_i;
    logic [3:0] hprot_i;
    logic hsmartlock_i;
    logic hready_i;
    logic [DATA_W-1:0] hrdata_o;
    logic hresp_o, hreadyout_o;

    ahb_s_top #(
        .ADDR_W(ADDR_W),
        .DATA_W(DATA_W),
        .ADDR_BASE(ADDR_BASE),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk), .rstn(rstn), .wait_req_i(wait_req_i),
        .hsel_i(hsel_i), .haddr_i(haddr_i), .hwdata_i(hwdata_i),
        .hwrite_i(hwrite_i), .hburst_i(hburst_i), .hsize_i(hsize_i),
        .htrans_i(htrans_i), .hprot_i(hprot_i),
        .hsmartlock_i(hsmartlock_i), .hready_i(hready_i),
        .hrdata_o(hrdata_o), .hresp_o(hresp_o),
        .hreadyout_o(hreadyout_o)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // One subordinate: global HREADY reflects its HREADYOUT.
    assign hready_i = hreadyout_o;

    // IMPORTANT:
    // Call this task on a posedge. It drives address/control using NBA,
    // waits until that address phase is accepted, then drives write data
    // for its following data phase. The NEXT call can immediately drive
    // the NEXT address phase on the SAME clock edge: no IDLE bubble.
    task automatic send_write_beat(
        input logic [ADDR_W-1:0] addr,
        input logic [DATA_W-1:0] data,
        input logic [2:0]        burst,
        input logic [1:0]        trans
    );
        hsel_i   <= 1'b1;
        haddr_i  <= addr;
        htrans_i <= trans;
        hburst_i <= burst;
        hsize_i  <= 3'b010; // 32-bit word
        hwrite_i <= 1'b1;
        hprot_i  <= 4'b0011;

        // Wait for acceptance of THIS address phase.
        // Address/control stay stable during HREADY=0.
        do begin
            @(posedge clk);
        end while (hready_i !== 1'b1);

        // Its data phase begins just after the accepting edge.
        // The prior data phase was sampled at this same edge.
        hwdata_i <= data;
    endtask

    // Drive IDLE after a valid address beat; do not change HWDATA.
    // Call on a posedge (normally directly after send_write_beat).
    task automatic idle_cycles(input int unsigned n);
        hsel_i   <= 1'b0;
        htrans_i <= IDLE;
        repeat (n) begin
            // Count accepted IDLE cycles, not stalled clock edges.
            do begin
                @(posedge clk);
            end while (hready_i !== 1'b1);
        end
    endtask

    //========================================
    // MANUAL TRANSACTION SEQUENCE
    //========================================
    initial begin : test_sequence
        rstn         <= 1'b0;
        hsel_i       <= 1'b0;
        haddr_i      <= '0;
        hwdata_i     <= '0;
        hwrite_i     <= 1'b0;
        hburst_i     <= 3'b000;
        hsize_i      <= 3'b010;
        htrans_i     <= IDLE;
        hprot_i      <= 4'b0011;
        hsmartlock_i <= 1'b0;

        repeat (4) @(posedge clk);
        rstn <= 1'b1;
        @(posedge clk);  // let registered HREADYOUT leave reset

        // SINGLE -> SINGLE (both address phases back-to-back).
        send_write_beat(32'h0000_0010, 32'h1111_1111, 3'b000, NONSEQ);
        send_write_beat(32'h0000_0020, 32'h2222_2222, 3'b000, NONSEQ);

        // Directly continue into INCR4 (no inserted IDLE).
        // If HREADY=0, the task holds the current AHB address phase.
        send_write_beat(32'h0000_0040, 32'h3333_3333, 3'b011, NONSEQ);
        send_write_beat(32'h0000_0044, 32'h4444_4444, 3'b011, SEQ);
        send_write_beat(32'h0000_0048, 32'h5555_5555, 3'b011, SEQ);
        send_write_beat(32'h0000_004C, 32'h6666_6666, 3'b011, SEQ);

        // Back-to-back INCR4 -> SINGLE.
        send_write_beat(32'h0000_00D0, 32'h7777_7777, 3'b000, NONSEQ);

        // Optional gap before another transaction:
        idle_cycles(3);
        send_write_beat(32'h0000_0060, 32'h8888_8888, 3'b000, NONSEQ);

        // Stop presenting addresses, but allow last data phase to finish.
        idle_cycles(8);
        $finish;
    end

    //========================================
    // INJECT WAIT (independent from transaction sequence)
    //========================================
    initial begin : wait_sequence
        wait_req_i <= 1'b0;
        wait (rstn === 1'b1);

        // Request wait while SINGLE at 0x20 is on its address phase.
        // Signal is active before the accepting clock edge.
        wait (hsel_i === 1'b1 &&
              htrans_i === NONSEQ &&
              haddr_i  === 32'h0000_0020);
        wait_req_i <= 1'b1;
        repeat (2) @(posedge clk);
        wait_req_i <= 1'b0;

        repeat (400) @(posedge clk);
        // To inject another wait, repeat the wait(...) / repeat(...) block
        // for whichever address phase you want to target.
    end

    // Passive console monitor, no checker.
    // $display samples OLD signals at posedge (before NBA updates).
    always @(posedge clk) begin
        if (rstn) begin
            $display("[%0t] HREADY=%b WAIT_REQ=%b HSEL=%b HTRANS=%02b HADDR=%08h HWDATA=%08h HRESP=%b",
                     $time, hready_i, wait_req_i, hsel_i, htrans_i,
                     haddr_i, hwdata_i, hresp_o);
        end
    end

endmodule

