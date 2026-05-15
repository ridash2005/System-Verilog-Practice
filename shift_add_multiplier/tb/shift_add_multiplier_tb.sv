//=============================================================================
// Testbench: shift_add_multiplier_tb
// Description: Extensive verification for the Signed Shift-and-Add Multiplier.
//
// Test Plan:
//   Test 1  - Reset Behavior
//   Test 2  - Positive × Positive  (3 × 2 = 6)
//   Test 3  - Positive × Negative  (7 × -3 = -21)
//   Test 4  - Negative × Positive  (-5 × 4 = -20)
//   Test 5  - Negative × Negative  (-6 × -7 = 42)
//   Test 6  - Multiply by Zero     (both sides)
//   Test 7  - Multiply by One      (identity property)
//   Test 8  - Multiply by -1       (negation property)
//   Test 9  - Max Positive × Max Positive  (127 × 127 = 16129)
//   Test 10 - Most Negative × Most Negative  (-128 × -128 = 16384)
//   Test 11 - Most Negative × -1  (-128 × -1 = 128)
//   Test 12 - Powers of Two
//   Test 13 - Commutativity (A × B == B × A)
//   Test 14 - Back-to-Back Operations (no reset between)
//   Test 15 - Busy / Done Handshake Timing
//   Test 16 - Random Stress Test (300 multiplications)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

`timescale 1ns / 1ps

module shift_add_multiplier_tb;

    //=========================================================================
    // Parameters
    //=========================================================================
    parameter N          = 8;
    parameter CLK_PERIOD = 10;

    //=========================================================================
    // DUT Signals
    //=========================================================================
    logic              clk;
    logic              rst_n;
    logic              start;
    logic [N-1:0]      multiplicand;
    logic [N-1:0]      multiplier;
    logic [2*N-1:0]    product;
    logic              done;
    logic              busy;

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
    shift_add_multiplier #(
        .N(N)
    ) dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .start         (start),
        .multiplicand  (multiplicand),
        .multiplier    (multiplier),
        .product       (product),
        .done          (done),
        .busy          (busy)
    );

    //=========================================================================
    // Clock Generation
    //=========================================================================
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    //=========================================================================
    // VCD Dump
    //=========================================================================
    initial begin
        $dumpfile("shift_add_multiplier_tb.vcd");
        $dumpvars(0, shift_add_multiplier_tb);
    end

    //=========================================================================
    // Helper Tasks
    //=========================================================================

    task automatic apply_reset();
        @(posedge clk);
        rst_n        <= 1'b0;
        start        <= 1'b0;
        multiplicand <= '0;
        multiplier   <= '0;
        repeat (3) @(posedge clk);
        rst_n <= 1'b1;
        @(posedge clk);
        @(negedge clk);
    endtask

    // Launch a multiplication and wait for done, return result
    task automatic do_multiply(
        input  logic [N-1:0]    a,
        input  logic [N-1:0]    b,
        output logic [2*N-1:0]  result
    );
        @(posedge clk);
        multiplicand <= a;
        multiplier   <= b;
        start        <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        // Wait for done pulse
        wait (done == 1'b1);
        @(negedge clk);
        result = product;
    endtask

    // Reference model: signed multiplication
    function automatic logic [2*N-1:0] expected_product(
        input logic [N-1:0] a,
        input logic [N-1:0] b
    );
        logic signed [N-1:0]   sa, sb;
        logic signed [2*N-1:0] sresult;
        sa = $signed(a);
        sb = $signed(b);
        sresult = sa * sb;
        return sresult;
    endfunction

    // Check one multiplication against the reference model
    task automatic check_multiply(
        input logic [N-1:0] a,
        input logic [N-1:0] b,
        input string label
    );
        logic [2*N-1:0] result;
        logic [2*N-1:0] expected;
        do_multiply(a, b, result);
        expected = expected_product(a, b);
        if (result !== expected) begin
            $display("  [FAIL] %s: %0d x %0d = got %0d (0x%04h), expected %0d (0x%04h)",
                     label,
                     $signed(a), $signed(b),
                     $signed(result), result,
                     $signed(expected), expected);
            total_errors++;
        end else begin
            $display("  [OK]   %s: %0d x %0d = %0d",
                     label, $signed(a), $signed(b), $signed(result));
        end
    endtask

    task automatic check(input bit condition, input string msg);
        if (!condition) begin
            $display("  [FAIL] %s", msg);
            total_errors++;
        end
    endtask

    task automatic start_test(input string name);
        test_num++;
        current_test_name = name;
        $display("\n");
        $display("===================================================================");
        $display("  TEST %0d: %s", test_num, name);
        $display("===================================================================");
        total_errors = 0;
    endtask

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
        rst_n        = 1'b0;
        start        = 1'b0;
        multiplicand = '0;
        multiplier   = '0;

        $display("\n");
        $display("###################################################################");
        $display("#                                                                 #");
        $display("#     SIGNED SHIFT-AND-ADD MULTIPLIER - VERIFICATION SUITE        #");
        $display("#     Operand Width N = %0d                                        #", N);
        $display("#                                                                 #");
        $display("###################################################################");

        //=====================================================================
        // TEST 1: Reset Behavior
        //=====================================================================
        start_test("Reset Behavior");
        apply_reset();

        check(done    == 1'b0, "Done should be LOW after reset");
        check(busy    == 1'b0, "Busy should be LOW after reset");
        check(product == '0,   $sformatf("Product should be 0 after reset, got 0x%04h", product));

        end_test();

        //=====================================================================
        // TEST 2: Positive × Positive
        //=====================================================================
        start_test("Positive x Positive (3 x 2 = 6)");
        apply_reset();
        check_multiply(8'd3,  8'd2,  "3 x 2");
        check_multiply(8'd5,  8'd5,  "5 x 5");
        check_multiply(8'd12, 8'd10, "12 x 10");
        end_test();

        //=====================================================================
        // TEST 3: Positive × Negative
        //=====================================================================
        start_test("Positive x Negative");
        apply_reset();
        check_multiply(8'd7,   -8'sd3,  "7 x -3");
        check_multiply(8'd100, -8'sd2,  "100 x -2");
        check_multiply(8'd1,   -8'sd128,"1 x -128");
        end_test();

        //=====================================================================
        // TEST 4: Negative × Positive
        //=====================================================================
        start_test("Negative x Positive");
        apply_reset();
        check_multiply(-8'sd5,   8'd4,   "-5 x 4");
        check_multiply(-8'sd50,  8'd3,   "-50 x 3");
        check_multiply(-8'sd128, 8'd1,   "-128 x 1");
        end_test();

        //=====================================================================
        // TEST 5: Negative × Negative
        //=====================================================================
        start_test("Negative x Negative");
        apply_reset();
        check_multiply(-8'sd6,   -8'sd7,   "-6 x -7");
        check_multiply(-8'sd10,  -8'sd10,  "-10 x -10");
        check_multiply(-8'sd128, -8'sd1,   "-128 x -1");
        end_test();

        //=====================================================================
        // TEST 6: Multiply by Zero
        //=====================================================================
        start_test("Multiply by Zero");
        apply_reset();
        check_multiply(8'd0,    8'd0,    "0 x 0");
        check_multiply(8'd42,   8'd0,    "42 x 0");
        check_multiply(8'd0,    8'd99,   "0 x 99");
        check_multiply(-8'sd50, 8'd0,    "-50 x 0");
        check_multiply(8'd0,    -8'sd75, "0 x -75");
        end_test();

        //=====================================================================
        // TEST 7: Multiply by One (Identity)
        //=====================================================================
        start_test("Multiply by One (Identity)");
        apply_reset();
        check_multiply(8'd1,     8'd1,     "1 x 1");
        check_multiply(8'd127,   8'd1,     "127 x 1");
        check_multiply(8'd1,     8'd127,   "1 x 127");
        check_multiply(-8'sd1,   8'd1,     "-1 x 1");
        check_multiply(-8'sd128, 8'd1,     "-128 x 1");
        check_multiply(8'd1,     -8'sd128, "1 x -128");
        end_test();

        //=====================================================================
        // TEST 8: Multiply by -1 (Negation)
        //=====================================================================
        start_test("Multiply by -1 (Negation)");
        apply_reset();
        check_multiply(8'd50,    -8'sd1, "50 x -1");
        check_multiply(-8'sd50,  -8'sd1, "-50 x -1");
        check_multiply(8'd127,   -8'sd1, "127 x -1");
        check_multiply(-8'sd1,   -8'sd1, "-1 x -1");
        end_test();

        //=====================================================================
        // TEST 9: Maximum Positive × Maximum Positive
        //=====================================================================
        start_test("Max Positive x Max Positive (127 x 127 = 16129)");
        apply_reset();
        check_multiply(8'd127, 8'd127, "127 x 127");
        end_test();

        //=====================================================================
        // TEST 10: Most Negative × Most Negative
        //=====================================================================
        start_test("Most Negative x Most Negative (-128 x -128 = 16384)");
        apply_reset();
        check_multiply(-8'sd128, -8'sd128, "-128 x -128");
        end_test();

        //=====================================================================
        // TEST 11: Most Negative × -1 (Asymmetric edge case)
        //=====================================================================
        start_test("Most Negative x -1 (-128 x -1 = 128)");
        apply_reset();
        check_multiply(-8'sd128, -8'sd1, "-128 x -1");
        end_test();

        //=====================================================================
        // TEST 12: Powers of Two
        //=====================================================================
        start_test("Powers of Two");
        apply_reset();
        check_multiply(8'd1,   8'd2,   "1 x 2");
        check_multiply(8'd1,   8'd4,   "1 x 4");
        check_multiply(8'd1,   8'd8,   "1 x 8");
        check_multiply(8'd1,   8'd16,  "1 x 16");
        check_multiply(8'd1,   8'd32,  "1 x 32");
        check_multiply(8'd1,   8'd64,  "1 x 64");
        check_multiply(8'd3,   8'd16,  "3 x 16");
        check_multiply(-8'sd7, 8'd8,   "-7 x 8");
        check_multiply(8'd64,  8'd64,  "64 x 64");
        end_test();

        //=====================================================================
        // TEST 13: Commutativity (A × B == B × A)
        //=====================================================================
        start_test("Commutativity (A x B == B x A)");
        apply_reset();

        begin
            logic [2*N-1:0] res_ab, res_ba;

            // Pair 1: 13 × -9
            do_multiply(8'd13, -8'sd9, res_ab);
            do_multiply(-8'sd9, 8'd13, res_ba);
            check(res_ab === res_ba,
                  $sformatf("13 x -9 (%0d) should equal -9 x 13 (%0d)",
                            $signed(res_ab), $signed(res_ba)));
            $display("  [OK]   13 x -9 = %0d,  -9 x 13 = %0d", $signed(res_ab), $signed(res_ba));

            // Pair 2: -100 × 50
            do_multiply(-8'sd100, 8'd50, res_ab);
            do_multiply(8'd50, -8'sd100, res_ba);
            check(res_ab === res_ba,
                  $sformatf("-100 x 50 (%0d) should equal 50 x -100 (%0d)",
                            $signed(res_ab), $signed(res_ba)));
            $display("  [OK]   -100 x 50 = %0d,  50 x -100 = %0d", $signed(res_ab), $signed(res_ba));

            // Pair 3: -128 × 127
            do_multiply(-8'sd128, 8'd127, res_ab);
            do_multiply(8'd127, -8'sd128, res_ba);
            check(res_ab === res_ba,
                  $sformatf("-128 x 127 (%0d) should equal 127 x -128 (%0d)",
                            $signed(res_ab), $signed(res_ba)));
            $display("  [OK]   -128 x 127 = %0d,  127 x -128 = %0d", $signed(res_ab), $signed(res_ba));
        end

        end_test();

        //=====================================================================
        // TEST 14: Back-to-Back Operations (no reset)
        //=====================================================================
        start_test("Back-to-Back Operations");
        apply_reset();

        check_multiply(8'd10,    8'd10,    "10 x 10");
        check_multiply(-8'sd20,  8'd5,     "-20 x 5");
        check_multiply(8'd100,   -8'sd2,   "100 x -2");
        check_multiply(-8'sd1,   -8'sd1,   "-1 x -1");
        check_multiply(8'd0,     8'd127,   "0 x 127");
        check_multiply(8'd127,   8'd0,     "127 x 0");
        check_multiply(-8'sd128, 8'd1,     "-128 x 1");
        check_multiply(8'd55,    8'd55,    "55 x 55");
        check_multiply(-8'sd99,  -8'sd99,  "-99 x -99");
        check_multiply(8'd11,    8'd11,    "11 x 11");

        end_test();

        //=====================================================================
        // TEST 15: Busy / Done Handshake Timing
        //=====================================================================
        start_test("Busy / Done Handshake Timing");
        apply_reset();

        // Verify busy goes HIGH after start and done pulses correctly
        @(posedge clk);
        multiplicand <= 8'd5;
        multiplier   <= 8'd3;
        start        <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        // After start, on the next negedge, busy should be HIGH
        @(negedge clk);
        check(busy == 1'b1, "Busy should be HIGH after start");
        check(done == 1'b0, "Done should be LOW while computing");

        // Wait for done
        wait (done == 1'b1);
        @(negedge clk);
        check(done == 1'b1, "Done should be HIGH when result is ready");
        check(busy == 1'b0, "Busy should be LOW when done");
        check($signed(product) == 15,
              $sformatf("Product should be 15, got %0d", $signed(product)));

        // On the next cycle, done should clear
        @(posedge clk);
        @(negedge clk);
        check(done == 1'b0, "Done should clear after one cycle");

        end_test();

        //=====================================================================
        // TEST 16: Random Stress Test (300 multiplications)
        //=====================================================================
        start_test("Random Stress Test (300 multiplications)");
        apply_reset();

        begin
            logic [N-1:0]      rand_a, rand_b;
            logic [2*N-1:0]    result, expected;

            for (int i = 0; i < 300; i++) begin
                rand_a = $urandom;
                rand_b = $urandom;

                do_multiply(rand_a, rand_b, result);
                expected = expected_product(rand_a, rand_b);

                if (result !== expected) begin
                    $display("  [FAIL] Iteration %0d: %0d x %0d = got %0d, expected %0d",
                             i, $signed(rand_a), $signed(rand_b),
                             $signed(result), $signed(expected));
                    total_errors++;
                end
            end

            if (total_errors == 0)
                $display("  All 300 random multiplications passed!");
        end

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
    // Watchdog Timer
    //=========================================================================
    initial begin
        #2000000;
        $display("\n[TIMEOUT] Simulation exceeded watchdog limit!\n");
        $finish;
    end

endmodule
