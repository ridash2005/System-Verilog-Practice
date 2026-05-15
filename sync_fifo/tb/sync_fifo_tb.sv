//=============================================================================
// Testbench: sync_fifo_tb
// Description: Extensive verification testbench for the Synchronous FIFO.
//
// Test Plan:
//   Test 1  - Reset Behavior
//   Test 2  - Single Write then Single Read
//   Test 3  - Fill FIFO to Full (verify full flag)
//   Test 4  - Drain FIFO to Empty (verify empty flag)
//   Test 5  - Overflow Detection (write when full)
//   Test 6  - Underflow Detection (read when empty)
//   Test 7  - Simultaneous Read & Write (steady-state)
//   Test 8  - Almost Full Threshold
//   Test 9  - Almost Empty Threshold
//   Test 10 - Pointer Wrap-Around (multiple fill/drain cycles)
//   Test 11 - Random Stress Test
//   Test 12 - Back-to-Back Write then Back-to-Back Read
//   Test 13 - Alternating Write/Read Pattern
//   Test 14 - Partial Fill, Partial Drain, Refill
//   Test 15 - Data Integrity (sequential pattern)
//
// Note on timing:
//   - DUT uses posedge clk for all sequential logic.
//   - rd_data is combinational = mem[rd_ptr]
//   - Testbench drives signals at posedge clk (NBA), samples at negedge clk.
//   - When rd_en is asserted at posedge N, rd_ptr advances on posedge N.
//     The data at the OLD rd_ptr is available combinationally BEFORE posedge N.
//     After posedge N, rd_data reflects the NEXT entry (new rd_ptr).
//   - Therefore, we sample rd_data at negedge AFTER the posedge where rd_en
//     was asserted. At that point rd_ptr has already advanced and rd_data shows
//     the next entry. So we need to capture rd_data at the negedge of the clock
//     cycle DURING which rd_en is active.
//
// Actually, let's simplify this. The standard approach:
//   Drive at posedge, sample at negedge (of the same cycle).
//   When rd_en is driven at posedge N (via NBA <=), it gets evaluated on
//   posedge N+1. The pointer advances on posedge N+1. rd_data between
//   posedge N and posedge N+1 shows mem[old_rd_ptr]. Between posedge N+1
//   and N+2, rd_data shows mem[new_rd_ptr].
//   So if rd_en is driven high at posedge N, the data for the read is
//   available at negedge N+1 (which is after posedge N+1 where rd_ptr
//   hasn't advanced yet because rd_en is only seen at posedge N+1).
//
//   Wait — NBA: at posedge N, we do rd_en <= 1'b1. This means rd_en
//   becomes 1 after all posedge N events, so it's 1 during the period
//   between posedge N and posedge N+1. rd_valid = rd_en && !empty
//   is combinational. On posedge N+1, the always_ff sees rd_valid=1
//   and advances rd_ptr.
//   
//   So rd_data = mem[rd_ptr]:
//     Between posedge N and posedge N+1: rd_data = mem[old_rd_ptr] ← this is what we want
//     After posedge N+1: rd_data = mem[old_rd_ptr + 1]
//   
//   Sample at negedge between posedge N and N+1 → correct!
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

`timescale 1ns / 1ps

module sync_fifo_tb;

    //=========================================================================
    // Parameters
    //=========================================================================
    parameter DATA_WIDTH              = 8;
    parameter FIFO_DEPTH              = 16;
    parameter ALMOST_FULL_THRESHOLD   = FIFO_DEPTH - 2;  // 14
    parameter ALMOST_EMPTY_THRESHOLD  = 2;
    parameter CLK_PERIOD              = 10;

    //=========================================================================
    // DUT Signals
    //=========================================================================
    logic                          clk;
    logic                          rst_n;
    logic                          wr_en;
    logic [DATA_WIDTH-1:0]         wr_data;
    logic                          rd_en;
    logic [DATA_WIDTH-1:0]         rd_data;
    logic                          full;
    logic                          empty;
    logic                          almost_full;
    logic                          almost_empty;
    logic                          overflow;
    logic                          underflow;
    logic [$clog2(FIFO_DEPTH):0]   count;

    //=========================================================================
    // Test Tracking
    //=========================================================================
    int test_num       = 0;
    int tests_passed   = 0;
    int tests_failed   = 0;
    int total_errors   = 0;
    string current_test_name;

    //=========================================================================
    // DUT Instantiation
    //=========================================================================
    sync_fifo #(
        .DATA_WIDTH             (DATA_WIDTH),
        .FIFO_DEPTH             (FIFO_DEPTH),
        .ALMOST_FULL_THRESHOLD  (ALMOST_FULL_THRESHOLD),
        .ALMOST_EMPTY_THRESHOLD (ALMOST_EMPTY_THRESHOLD)
    ) dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .wr_en        (wr_en),
        .wr_data      (wr_data),
        .rd_en        (rd_en),
        .rd_data      (rd_data),
        .full         (full),
        .empty        (empty),
        .almost_full  (almost_full),
        .almost_empty (almost_empty),
        .overflow     (overflow),
        .underflow    (underflow),
        .count        (count)
    );

    //=========================================================================
    // Clock Generation
    //=========================================================================
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    //=========================================================================
    // VCD Dump for Waveform Viewing
    //=========================================================================
    initial begin
        $dumpfile("sync_fifo_tb.vcd");
        $dumpvars(0, sync_fifo_tb);
    end

    //=========================================================================
    // Helper Tasks
    //=========================================================================

    // Apply reset: drives at posedge, waits a few cycles
    task automatic apply_reset();
        @(posedge clk);
        rst_n   <= 1'b0;
        wr_en   <= 1'b0;
        rd_en   <= 1'b0;
        wr_data <= '0;
        repeat (3) @(posedge clk);
        rst_n   <= 1'b1;
        @(posedge clk); // One cycle after reset de-asserts
        @(negedge clk); // Sample point: status flags are stable
    endtask

    // Check a condition, log error if failed
    task automatic check(input bit condition, input string msg);
        if (!condition) begin
            $display("  [FAIL] %s", msg);
            total_errors++;
        end
    endtask

    // Start a new test
    task automatic start_test(input string name);
        test_num++;
        current_test_name = name;
        $display("\n");
        $display("===================================================================");
        $display("  TEST %0d: %s", test_num, name);
        $display("===================================================================");
        total_errors = 0;
    endtask

    // End the current test
    task automatic end_test();
        if (total_errors == 0) begin
            $display("  [PASS] Test %0d: %s", test_num, current_test_name);
            tests_passed++;
        end else begin
            $display("  [FAIL] Test %0d: %s  (%0d errors)", test_num, current_test_name, total_errors);
            tests_failed++;
        end
    endtask

    //=========================================================================
    // Main Test Sequence
    //=========================================================================
    initial begin
        // Initialize
        rst_n   = 1'b0;
        wr_en   = 1'b0;
        rd_en   = 1'b0;
        wr_data = '0;

        $display("\n");
        $display("###################################################################");
        $display("#                                                                 #");
        $display("#           SYNCHRONOUS FIFO - VERIFICATION SUITE                 #");
        $display("#           DATA_WIDTH=%0d  FIFO_DEPTH=%0d                          #", DATA_WIDTH, FIFO_DEPTH);
        $display("#                                                                 #");
        $display("###################################################################");

        //=====================================================================
        // TEST 1: Reset Behavior
        //=====================================================================
        start_test("Reset Behavior");
        apply_reset();

        check(empty       == 1'b1, "Empty flag should be HIGH after reset");
        check(full        == 1'b0, "Full flag should be LOW after reset");
        check(almost_full == 1'b0, "Almost-full should be LOW after reset");
        check(count       == 0,    $sformatf("Count should be 0 after reset, got %0d", count));
        check(overflow    == 1'b0, "Overflow should be LOW after reset");
        check(underflow   == 1'b0, "Underflow should be LOW after reset");

        end_test();

        //=====================================================================
        // TEST 2: Single Write then Single Read
        //=====================================================================
        start_test("Single Write then Single Read");
        apply_reset();

        // Write one word: drive at posedge, hold for one cycle
        @(posedge clk);
        wr_en   <= 1'b1;
        wr_data <= 8'hA5;
        @(posedge clk);
        wr_en <= 1'b0;

        // Wait for count to update and sample at negedge
        @(negedge clk);
        check(empty == 1'b0, "Empty should be LOW after writing one word");
        check(count == 1,    $sformatf("Count should be 1, got %0d", count));

        // Read: assert rd_en, sample rd_data at negedge of that same cycle
        @(posedge clk);
        rd_en <= 1'b1;
        @(negedge clk);
        // rd_en became 1 after posedge (NBA). rd_ptr is still old (hasn't advanced yet).
        // rd_data = mem[old_rd_ptr] = 0xA5
        check(rd_data == 8'hA5, $sformatf("Read data mismatch: expected 0xA5, got 0x%02h", rd_data));
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(empty == 1'b1, "Empty should be HIGH after reading the only word");
        check(count == 0,    $sformatf("Count should be 0, got %0d", count));

        end_test();

        //=====================================================================
        // TEST 3: Fill FIFO to Full
        //=====================================================================
        start_test("Fill FIFO to Full");
        apply_reset();

        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(full  == 1'b1, "Full flag should be HIGH when FIFO is full");
        check(empty == 1'b0, "Empty flag should be LOW when FIFO is full");
        check(count == FIFO_DEPTH, $sformatf("Count should be %0d, got %0d", FIFO_DEPTH, count));

        end_test();

        //=====================================================================
        // TEST 4: Drain FIFO to Empty
        //=====================================================================
        start_test("Drain FIFO to Empty");
        // FIFO is still full from previous test

        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(posedge clk);
            rd_en <= 1'b1;
        end
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(empty == 1'b1, "Empty flag should be HIGH after draining");
        check(full  == 1'b0, "Full flag should be LOW after draining");
        check(count == 0,    $sformatf("Count should be 0, got %0d", count));

        end_test();

        //=====================================================================
        // TEST 5: Overflow Detection
        //=====================================================================
        start_test("Overflow Detection");
        apply_reset();

        // Fill FIFO
        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;
        @(negedge clk); // full is now asserted

        // Attempt to write one more (should trigger overflow on next posedge)
        @(posedge clk);
        wr_en   <= 1'b1;
        wr_data <= 8'hFF;
        @(posedge clk);
        wr_en <= 1'b0;

        // Overflow is registered — it's set on the posedge where wr_en && full.
        // Check after that posedge settles.
        @(negedge clk);
        check(overflow == 1'b1, "Overflow flag should be asserted");
        check(count == FIFO_DEPTH, $sformatf("Count should still be %0d, got %0d", FIFO_DEPTH, count));

        end_test();

        //=====================================================================
        // TEST 6: Underflow Detection
        //=====================================================================
        start_test("Underflow Detection");
        apply_reset();

        // Attempt to read from empty FIFO
        @(posedge clk);
        rd_en <= 1'b1;
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(underflow == 1'b1, "Underflow flag should be asserted");
        check(count == 0, $sformatf("Count should remain 0, got %0d", count));

        end_test();

        //=====================================================================
        // TEST 7: Simultaneous Read & Write (Steady State)
        //=====================================================================
        start_test("Simultaneous Read & Write");
        apply_reset();

        // Pre-fill with 8 entries
        for (int i = 0; i < 8; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        begin
            int pre_count;
            pre_count = count;
            $display("  Pre-fill count = %0d", pre_count);

            // Simultaneous read + write for 10 cycles
            for (int i = 0; i < 10; i++) begin
                @(posedge clk);
                wr_en   <= 1'b1;
                rd_en   <= 1'b1;
                wr_data <= (8 + i);
            end
            @(posedge clk);
            wr_en <= 1'b0;
            rd_en <= 1'b0;

            @(negedge clk);
            check(count == pre_count,
                  $sformatf("Count should remain %0d after equal reads/writes, got %0d", pre_count, count));
        end

        end_test();

        //=====================================================================
        // TEST 8: Almost Full Threshold
        //=====================================================================
        start_test("Almost Full Threshold");
        apply_reset();

        // Fill to ALMOST_FULL_THRESHOLD - 1
        for (int i = 0; i < ALMOST_FULL_THRESHOLD - 1; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(almost_full == 1'b0,
              $sformatf("Almost-full should be LOW at count %0d (threshold=%0d)", count, ALMOST_FULL_THRESHOLD));

        // Write one more to reach threshold
        @(posedge clk);
        wr_en   <= 1'b1;
        wr_data <= 8'hBB;
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(almost_full == 1'b1,
              $sformatf("Almost-full should be HIGH at count %0d (threshold=%0d)", count, ALMOST_FULL_THRESHOLD));

        end_test();

        //=====================================================================
        // TEST 9: Almost Empty Threshold
        //=====================================================================
        start_test("Almost Empty Threshold");
        apply_reset();

        // Write 3 entries
        for (int i = 0; i < 3; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(almost_empty == 1'b0,
              $sformatf("Almost-empty should be LOW at count %0d (threshold=%0d)", count, ALMOST_EMPTY_THRESHOLD));

        // Read one → count = 2
        @(posedge clk);
        rd_en <= 1'b1;
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(almost_empty == 1'b1,
              $sformatf("Almost-empty should be HIGH at count %0d (threshold=%0d)", count, ALMOST_EMPTY_THRESHOLD));

        // Read one more → count = 1
        @(posedge clk);
        rd_en <= 1'b1;
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(almost_empty == 1'b1,
              $sformatf("Almost-empty should still be HIGH at count %0d", count));

        end_test();

        //=====================================================================
        // TEST 10: Pointer Wrap-Around (3 full cycles)
        //=====================================================================
        start_test("Pointer Wrap-Around (3 full cycles)");
        apply_reset();

        for (int cycle = 0; cycle < 3; cycle++) begin
            $display("  --- Wrap-around cycle %0d ---", cycle);

            // Fill completely
            for (int i = 0; i < FIFO_DEPTH; i++) begin
                @(posedge clk);
                wr_en   <= 1'b1;
                wr_data <= (cycle * FIFO_DEPTH + i);
            end
            @(posedge clk);
            wr_en <= 1'b0;

            @(negedge clk);
            check(full == 1'b1, $sformatf("Cycle %0d: Full should be HIGH", cycle));

            // Drain completely and verify data order
            for (int i = 0; i < FIFO_DEPTH; i++) begin
                @(posedge clk);
                rd_en <= 1'b1;
                @(negedge clk); // sample rd_data: shows data for old rd_ptr
                begin
                    logic [DATA_WIDTH-1:0] expected_val;
                    expected_val = (cycle * FIFO_DEPTH + i) & {DATA_WIDTH{1'b1}};
                    if (rd_data !== expected_val) begin
                        $display("  [FAIL] Cycle %0d entry %0d: expected 0x%02h, got 0x%02h",
                                 cycle, i, expected_val, rd_data);
                        total_errors++;
                    end
                end
            end
            @(posedge clk);
            rd_en <= 1'b0;

            @(negedge clk);
            check(empty == 1'b1, $sformatf("Cycle %0d: Empty should be HIGH", cycle));
        end

        end_test();

        //=====================================================================
        // TEST 11: Random Stress Test (500 operations)
        //=====================================================================
        start_test("Random Stress Test (500 operations)");
        apply_reset();

        begin
            int ref_count;
            logic [DATA_WIDTH-1:0] ref_queue [$];
            logic do_write, do_read;

            ref_count = 0;

            for (int i = 0; i < 500; i++) begin
                do_write = ($urandom_range(0, 1) == 1) && (ref_count < FIFO_DEPTH);
                do_read  = ($urandom_range(0, 1) == 1) && (ref_count > 0);

                @(posedge clk);
                wr_en <= do_write;
                rd_en <= do_read;
                if (do_write) begin
                    wr_data <= i[DATA_WIDTH-1:0];
                end

                // Sample rd_data at negedge — rd_ptr hasn't advanced yet
                @(negedge clk);
                if (do_read) begin
                    begin
                        logic [DATA_WIDTH-1:0] expected_val;
                        expected_val = ref_queue.pop_front();
                        if (rd_data !== expected_val) begin
                            $display("  [FAIL] Iteration %0d: expected 0x%02h, got 0x%02h",
                                     i, expected_val, rd_data);
                            total_errors++;
                        end
                    end
                end

                // Update reference model
                if (do_write) ref_queue.push_back(i[DATA_WIDTH-1:0]);
                if (do_write && !do_read) ref_count++;
                if (do_read && !do_write) ref_count--;
            end
            @(posedge clk);
            wr_en <= 1'b0;
            rd_en <= 1'b0;

            @(negedge clk);
            check(count == ref_count,
                  $sformatf("After stress test: expected count=%0d, got %0d", ref_count, count));
        end

        end_test();

        //=====================================================================
        // TEST 12: Back-to-Back Write then Back-to-Back Read
        //=====================================================================
        start_test("Back-to-Back Write then Back-to-Back Read");
        apply_reset();

        // Write 10 words back-to-back
        for (int i = 0; i < 10; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= (i * 17) & 8'hFF;
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(count == 10, $sformatf("Count should be 10, got %0d", count));

        // Read 10 words back-to-back, sample at negedge
        for (int i = 0; i < 10; i++) begin
            @(posedge clk);
            rd_en <= 1'b1;
            @(negedge clk);
            begin
                logic [DATA_WIDTH-1:0] expected_val;
                expected_val = (i * 17) & 8'hFF;
                if (rd_data !== expected_val) begin
                    $display("  [FAIL] Word %0d: expected 0x%02h, got 0x%02h",
                             i, expected_val, rd_data);
                    total_errors++;
                end
            end
        end
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(empty == 1'b1, "FIFO should be empty after reading all");

        end_test();

        //=====================================================================
        // TEST 13: Alternating Write/Read Pattern
        //=====================================================================
        start_test("Alternating Write/Read Pattern");
        apply_reset();

        for (int i = 0; i < 20; i++) begin
            // Write
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
            @(posedge clk);
            wr_en <= 1'b0;

            // Read: assert rd_en, sample at negedge
            @(posedge clk);
            rd_en <= 1'b1;
            @(negedge clk);
            if (rd_data !== i[DATA_WIDTH-1:0]) begin
                $display("  [FAIL] Alternating pair %0d: expected 0x%02h, got 0x%02h",
                         i, i[DATA_WIDTH-1:0], rd_data);
                total_errors++;
            end
            @(posedge clk);
            rd_en <= 1'b0;
        end

        @(negedge clk);
        check(empty == 1'b1, "FIFO should be empty after alternating pattern");

        end_test();

        //=====================================================================
        // TEST 14: Partial Fill, Partial Drain, Refill
        //=====================================================================
        start_test("Partial Fill / Drain / Refill");
        apply_reset();

        // Write 8
        for (int i = 0; i < 8; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= 8'h10 + i;
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(count == 8, $sformatf("Count should be 8, got %0d", count));

        // Read 4
        for (int i = 0; i < 4; i++) begin
            @(posedge clk);
            rd_en <= 1'b1;
        end
        @(posedge clk);
        rd_en <= 1'b0;

        @(negedge clk);
        check(count == 4, $sformatf("Count should be 4, got %0d", count));

        // Refill to FIFO_DEPTH
        for (int i = 0; i < FIFO_DEPTH - 4; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= 8'h30 + i;
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);
        check(full == 1'b1, "FIFO should be full after refill");

        end_test();

        //=====================================================================
        // TEST 15: Data Integrity - Sequential Pattern
        //=====================================================================
        start_test("Data Integrity - Full Sequential Pattern");
        apply_reset();

        // Write 0..FIFO_DEPTH-1
        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(posedge clk);
            wr_en   <= 1'b1;
            wr_data <= i[DATA_WIDTH-1:0];
        end
        @(posedge clk);
        wr_en <= 1'b0;

        @(negedge clk);

        // Read all and verify (sample rd_data at negedge after asserting rd_en)
        for (int i = 0; i < FIFO_DEPTH; i++) begin
            @(posedge clk);
            rd_en <= 1'b1;
            @(negedge clk);
            if (rd_data !== i[DATA_WIDTH-1:0]) begin
                $display("  [FAIL] Entry %0d: expected 0x%02h, got 0x%02h",
                         i, i[DATA_WIDTH-1:0], rd_data);
                total_errors++;
            end
        end
        @(posedge clk);
        rd_en <= 1'b0;

        check(total_errors == 0, "All sequential data should match");

        end_test();

        //=====================================================================
        // FINAL SUMMARY
        //=====================================================================
        $display("\n");
        $display("###################################################################");
        $display("#                                                                 #");
        $display("#                    VERIFICATION SUMMARY                         #");
        $display("#                                                                 #");
        $display("###################################################################");
        $display("#  Total Tests : %0d", tests_passed + tests_failed);
        $display("#  Passed      : %0d", tests_passed);
        $display("#  Failed      : %0d", tests_failed);
        $display("#                                                                 #");
        if (tests_failed == 0)
            $display("#  >>> ALL TESTS PASSED <<<                                       #");
        else
            $display("#  >>> SOME TESTS FAILED <<<                                      #");
        $display("#                                                                 #");
        $display("###################################################################");
        $display("\n");

        $finish;
    end

    //=========================================================================
    // Watchdog Timer - prevent infinite hangs
    //=========================================================================
    initial begin
        #500000;
        $display("\n[TIMEOUT] Simulation exceeded watchdog limit!\n");
        $finish;
    end

endmodule
