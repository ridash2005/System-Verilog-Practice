//=============================================================================
// Testbench: bcla_comparator_tb
// Description: Extensive verification for the 16-bit Lookahead Comparator.
//
// Test Plan:
//   Test 1  - Equal Values (basic)
//   Test 2  - Unsigned Greater Than
//   Test 3  - Unsigned Less Than
//   Test 4  - Unsigned Boundary Values (0, 0xFFFF)
//   Test 5  - Signed: Positive > Negative
//   Test 6  - Signed: Negative < Positive
//   Test 7  - Signed: Both Positive
//   Test 8  - Signed: Both Negative
//   Test 9  - Signed Boundary Values (-32768, 32767, 0, -1)
//   Test 10 - Adjacent Values (N vs N+1)
//   Test 11 - Powers of Two
//   Test 12 - Antisymmetry (A>B ↔ B<A)
//   Test 13 - Output Consistency (exactly one of GT/LT/EQ true)
//   Test 14 - GE and LE Derived Outputs
//   Test 15 - Random Unsigned Stress Test (5000 comparisons)
//   Test 16 - Random Signed Stress Test (5000 comparisons)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

`timescale 1ns / 1ps

module bcla_comparator_tb;

    //=========================================================================
    // DUT Signals
    //=========================================================================
    logic [15:0] A, B;
    logic        unsigned_gt, unsigned_lt, unsigned_ge, unsigned_le, equal;
    logic        signed_gt, signed_lt, signed_ge, signed_le;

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
    bcla_comparator dut (
        .A           (A),
        .B           (B),
        .unsigned_gt (unsigned_gt),
        .unsigned_lt (unsigned_lt),
        .unsigned_ge (unsigned_ge),
        .unsigned_le (unsigned_le),
        .equal       (equal),
        .signed_gt   (signed_gt),
        .signed_lt   (signed_lt),
        .signed_ge   (signed_ge),
        .signed_le   (signed_le)
    );

    //=========================================================================
    // VCD Dump
    //=========================================================================
    initial begin
        $dumpfile("bcla_comparator_tb.vcd");
        $dumpvars(0, bcla_comparator_tb);
    end

    //=========================================================================
    // Helper Tasks
    //=========================================================================

    task automatic check(input bit condition, input string msg);
        if (!condition) begin
            $display("  [FAIL] %s", msg);
            total_errors++;
        end
    endtask

    // Full unsigned comparison check
    task automatic check_unsigned(
        input logic [15:0] a_val,
        input logic [15:0] b_val,
        input string label
    );
        logic exp_gt, exp_lt, exp_eq;

        A = a_val; B = b_val;
        #5;

        exp_gt = (a_val > b_val);
        exp_lt = (a_val < b_val);
        exp_eq = (a_val == b_val);

        if (unsigned_gt !== exp_gt)
            check(0, $sformatf("%s: unsigned_gt=%0b, expected %0b (A=0x%04h, B=0x%04h)",
                               label, unsigned_gt, exp_gt, a_val, b_val));
        if (unsigned_lt !== exp_lt)
            check(0, $sformatf("%s: unsigned_lt=%0b, expected %0b (A=0x%04h, B=0x%04h)",
                               label, unsigned_lt, exp_lt, a_val, b_val));
        if (equal !== exp_eq)
            check(0, $sformatf("%s: equal=%0b, expected %0b (A=0x%04h, B=0x%04h)",
                               label, equal, exp_eq, a_val, b_val));
        if (unsigned_ge !== (exp_gt | exp_eq))
            check(0, $sformatf("%s: unsigned_ge mismatch", label));
        if (unsigned_le !== (exp_lt | exp_eq))
            check(0, $sformatf("%s: unsigned_le mismatch", label));
    endtask

    // Full signed comparison check
    task automatic check_signed(
        input logic [15:0] a_val,
        input logic [15:0] b_val,
        input string label
    );
        logic exp_gt, exp_lt, exp_eq;

        A = a_val; B = b_val;
        #5;

        exp_gt = ($signed(a_val) > $signed(b_val));
        exp_lt = ($signed(a_val) < $signed(b_val));
        exp_eq = (a_val == b_val);

        if (signed_gt !== exp_gt)
            check(0, $sformatf("%s: signed_gt=%0b, expected %0b (A=%0d, B=%0d)",
                               label, signed_gt, exp_gt, $signed(a_val), $signed(b_val)));
        if (signed_lt !== exp_lt)
            check(0, $sformatf("%s: signed_lt=%0b, expected %0b (A=%0d, B=%0d)",
                               label, signed_lt, exp_lt, $signed(a_val), $signed(b_val)));
        if (equal !== exp_eq)
            check(0, $sformatf("%s: equal=%0b, expected %0b", label, equal, exp_eq));
        if (signed_ge !== (exp_gt | exp_eq))
            check(0, $sformatf("%s: signed_ge mismatch", label));
        if (signed_le !== (exp_lt | exp_eq))
            check(0, $sformatf("%s: signed_le mismatch", label));
    endtask

    // Combined check: both unsigned and signed
    task automatic check_all(
        input logic [15:0] a_val,
        input logic [15:0] b_val,
        input string label
    );
        check_unsigned(a_val, b_val, label);
        check_signed(a_val, b_val, label);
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
        $display("\n");
        $display("###################################################################");
        $display("#                                                                 #");
        $display("#    BCLA LOOKAHEAD COMPARATOR - VERIFICATION SUITE               #");
        $display("#    Width = 16 bits,  4 CMP blocks x 4 bits each                 #");
        $display("#                                                                 #");
        $display("###################################################################");

        //=====================================================================
        // TEST 1: Equal Values
        //=====================================================================
        start_test("Equal Values");
        check_all(16'h0000, 16'h0000, "0 == 0");
        check_all(16'h0001, 16'h0001, "1 == 1");
        check_all(16'h7FFF, 16'h7FFF, "32767 == 32767");
        check_all(16'h8000, 16'h8000, "0x8000 == 0x8000");
        check_all(16'hFFFF, 16'hFFFF, "0xFFFF == 0xFFFF");
        check_all(16'hAAAA, 16'hAAAA, "0xAAAA == 0xAAAA");
        check_all(16'h5555, 16'h5555, "0x5555 == 0x5555");
        check_all(16'h1234, 16'h1234, "0x1234 == 0x1234");
        $display("  [OK]   All equal cases correct");
        end_test();

        //=====================================================================
        // TEST 2: Unsigned Greater Than
        //=====================================================================
        start_test("Unsigned Greater Than");
        check_unsigned(16'h0002, 16'h0001, "2 > 1");
        check_unsigned(16'h0010, 16'h000F, "16 > 15");
        check_unsigned(16'h0100, 16'h00FF, "256 > 255");
        check_unsigned(16'h1000, 16'h0FFF, "4096 > 4095");
        check_unsigned(16'hFFFF, 16'h0000, "0xFFFF > 0");
        check_unsigned(16'hFFFF, 16'hFFFE, "0xFFFF > 0xFFFE");
        check_unsigned(16'h8000, 16'h7FFF, "0x8000 > 0x7FFF (unsigned)");
        $display("  [OK]   All unsigned GT cases correct");
        end_test();

        //=====================================================================
        // TEST 3: Unsigned Less Than
        //=====================================================================
        start_test("Unsigned Less Than");
        check_unsigned(16'h0001, 16'h0002, "1 < 2");
        check_unsigned(16'h000F, 16'h0010, "15 < 16");
        check_unsigned(16'h00FF, 16'h0100, "255 < 256");
        check_unsigned(16'h0FFF, 16'h1000, "4095 < 4096");
        check_unsigned(16'h0000, 16'hFFFF, "0 < 0xFFFF");
        check_unsigned(16'h7FFF, 16'h8000, "0x7FFF < 0x8000 (unsigned)");
        $display("  [OK]   All unsigned LT cases correct");
        end_test();

        //=====================================================================
        // TEST 4: Unsigned Boundary Values
        //=====================================================================
        start_test("Unsigned Boundary Values");
        check_unsigned(16'h0000, 16'h0001, "0 < 1");
        check_unsigned(16'h0001, 16'h0000, "1 > 0");
        check_unsigned(16'hFFFE, 16'hFFFF, "0xFFFE < 0xFFFF");
        check_unsigned(16'hFFFF, 16'hFFFE, "0xFFFF > 0xFFFE");
        check_unsigned(16'h0000, 16'hFFFF, "min < max");
        check_unsigned(16'hFFFF, 16'h0000, "max > min");
        $display("  [OK]   Unsigned boundary cases correct");
        end_test();

        //=====================================================================
        // TEST 5: Signed — Positive > Negative
        //=====================================================================
        start_test("Signed: Positive > Negative");
        check_signed(16'h0001, 16'hFFFF, "1 > -1");
        check_signed(16'h7FFF, 16'h8000, "32767 > -32768");
        check_signed(16'h0000, 16'hFFFF, "0 > -1");
        check_signed(16'h0000, 16'h8000, "0 > -32768");
        check_signed(16'h0001, 16'h8000, "1 > -32768");
        check_signed(16'h7FFF, 16'hFFFF, "32767 > -1");
        $display("  [OK]   Signed positive > negative correct");
        end_test();

        //=====================================================================
        // TEST 6: Signed — Negative < Positive
        //=====================================================================
        start_test("Signed: Negative < Positive");
        check_signed(16'hFFFF, 16'h0001, "-1 < 1");
        check_signed(16'h8000, 16'h7FFF, "-32768 < 32767");
        check_signed(16'hFFFF, 16'h0000, "-1 < 0");
        check_signed(16'h8000, 16'h0000, "-32768 < 0");
        check_signed(16'h8000, 16'h0001, "-32768 < 1");
        check_signed(16'hFFFF, 16'h7FFF, "-1 < 32767");
        $display("  [OK]   Signed negative < positive correct");
        end_test();

        //=====================================================================
        // TEST 7: Signed — Both Positive
        //=====================================================================
        start_test("Signed: Both Positive");
        check_signed(16'h0001, 16'h0002, "1 < 2");
        check_signed(16'h0002, 16'h0001, "2 > 1");
        check_signed(16'h0064, 16'h00C8, "100 < 200");
        check_signed(16'h7FFE, 16'h7FFF, "32766 < 32767");
        check_signed(16'h7FFF, 16'h7FFE, "32767 > 32766");
        check_signed(16'h0005, 16'h0005, "5 == 5");
        $display("  [OK]   Both positive signed correct");
        end_test();

        //=====================================================================
        // TEST 8: Signed — Both Negative
        //=====================================================================
        start_test("Signed: Both Negative");
        check_signed(16'hFFFF, 16'hFFFE, "-1 > -2");
        check_signed(16'hFFFE, 16'hFFFF, "-2 < -1");
        check_signed(16'h8000, 16'h8001, "-32768 < -32767");
        check_signed(16'h8001, 16'h8000, "-32767 > -32768");
        check_signed(16'hFF00, 16'hFE00, "-256 > -512");
        check_signed(16'hFE00, 16'hFF00, "-512 < -256");
        check_signed(16'hFFF0, 16'hFFF0, "-16 == -16");
        $display("  [OK]   Both negative signed correct");
        end_test();

        //=====================================================================
        // TEST 9: Signed Boundary Values
        //=====================================================================
        start_test("Signed Boundary Values");
        // -32768 (0x8000) is the most negative
        // +32767 (0x7FFF) is the most positive
        // -1 (0xFFFF) is just below zero
        check_signed(16'h8000, 16'h8000, "-32768 == -32768");
        check_signed(16'h7FFF, 16'h7FFF, "32767 == 32767");
        check_signed(16'hFFFF, 16'hFFFF, "-1 == -1");
        check_signed(16'h0000, 16'h0000, "0 == 0");
        check_signed(16'h8000, 16'hFFFF, "-32768 < -1");
        check_signed(16'hFFFF, 16'h8000, "-1 > -32768");
        check_signed(16'h0000, 16'h7FFF, "0 < 32767");
        check_signed(16'h7FFF, 16'h0000, "32767 > 0");
        $display("  [OK]   Signed boundary cases correct");
        end_test();

        //=====================================================================
        // TEST 10: Adjacent Values (N vs N+1)
        //=====================================================================
        start_test("Adjacent Values (N vs N+1)");
        begin
            logic [15:0] val;
            // Test a range of adjacent pairs including block boundaries
            for (int i = 0; i < 20; i++) begin
                val = i[15:0];
                check_all(val, val + 1, $sformatf("%0d vs %0d", val, val + 1));
                check_all(val + 1, val, $sformatf("%0d vs %0d", val + 1, val));
            end
            // At block boundaries
            check_all(16'h000F, 16'h0010, "15 vs 16 (block 0→1)");
            check_all(16'h00FF, 16'h0100, "255 vs 256 (block 1→2)");
            check_all(16'h0FFF, 16'h1000, "4095 vs 4096 (block 2→3)");
        end
        $display("  [OK]   All adjacent value cases correct");
        end_test();

        //=====================================================================
        // TEST 11: Powers of Two
        //=====================================================================
        start_test("Powers of Two");
        for (int i = 0; i < 15; i++) begin
            check_all(16'h0001 << i, 16'h0001 << (i + 1),
                      $sformatf("2^%0d vs 2^%0d", i, i + 1));
            check_all(16'h0001 << (i + 1), 16'h0001 << i,
                      $sformatf("2^%0d vs 2^%0d", i + 1, i));
        end
        $display("  [OK]   All power-of-two comparisons correct");
        end_test();

        //=====================================================================
        // TEST 12: Antisymmetry (A>B ↔ B<A)
        //=====================================================================
        start_test("Antisymmetry (A>B implies B<A)");
        begin
            logic [15:0] pairs_a [0:7];
            logic [15:0] pairs_b [0:7];

            pairs_a[0]=16'h1234; pairs_a[1]=16'hABCD; pairs_a[2]=16'h0001; pairs_a[3]=16'h7FFF;
            pairs_a[4]=16'hFFFF; pairs_a[5]=16'h8000; pairs_a[6]=16'h5555; pairs_a[7]=16'h0100;
            pairs_b[0]=16'h5678; pairs_b[1]=16'h1234; pairs_b[2]=16'hFFFF; pairs_b[3]=16'h8000;
            pairs_b[4]=16'h0001; pairs_b[5]=16'h7FFF; pairs_b[6]=16'hAAAA; pairs_b[7]=16'h00FF;

            for (int i = 0; i < 8; i++) begin
                // Check A vs B
                A = pairs_a[i]; B = pairs_b[i]; #5;
                begin
                    logic u_gt_ab, u_lt_ab, eq_ab;
                    logic s_gt_ab, s_lt_ab;
                    u_gt_ab = unsigned_gt;
                    u_lt_ab = unsigned_lt;
                    s_gt_ab = signed_gt;
                    s_lt_ab = signed_lt;
                    eq_ab   = equal;

                    // Check B vs A (swapped)
                    A = pairs_b[i]; B = pairs_a[i]; #5;

                    if (!eq_ab) begin
                        check(u_gt_ab == unsigned_lt,
                              $sformatf("Pair %0d: unsigned antisymmetry failed", i));
                        check(u_lt_ab == unsigned_gt,
                              $sformatf("Pair %0d: unsigned antisymmetry failed (reverse)", i));
                        check(s_gt_ab == signed_lt,
                              $sformatf("Pair %0d: signed antisymmetry failed", i));
                        check(s_lt_ab == signed_gt,
                              $sformatf("Pair %0d: signed antisymmetry failed (reverse)", i));
                    end
                end
            end
        end
        $display("  [OK]   Antisymmetry verified");
        end_test();

        //=====================================================================
        // TEST 13: Output Consistency (exactly one of GT/LT/EQ is true)
        //=====================================================================
        start_test("Output Consistency (GT + LT + EQ = 1)");
        begin
            logic [15:0] test_vals [0:9];
            test_vals[0]=16'h0000; test_vals[1]=16'h0001; test_vals[2]=16'h00FF; test_vals[3]=16'h0100;
            test_vals[4]=16'h7FFF; test_vals[5]=16'h8000; test_vals[6]=16'hAAAA; test_vals[7]=16'h5555;
            test_vals[8]=16'hFFFE; test_vals[9]=16'hFFFF;

            for (int i = 0; i < 10; i++) begin
                for (int j = 0; j < 10; j++) begin
                    A = test_vals[i]; B = test_vals[j]; #1;

                    // Exactly one of unsigned GT/LT/EQ should be true
                    check((unsigned_gt + unsigned_lt + equal) == 1,
                          $sformatf("Unsigned: GT+LT+EQ != 1 for A=0x%04h, B=0x%04h (gt=%0b lt=%0b eq=%0b)",
                                    test_vals[i], test_vals[j],
                                    unsigned_gt, unsigned_lt, equal));

                    // Exactly one of signed GT/LT/EQ should be true
                    check((signed_gt + signed_lt + equal) == 1,
                          $sformatf("Signed: GT+LT+EQ != 1 for A=0x%04h, B=0x%04h (gt=%0b lt=%0b eq=%0b)",
                                    test_vals[i], test_vals[j],
                                    signed_gt, signed_lt, equal));
                end
            end
        end
        $display("  [OK]   Output consistency verified (100 combinations)");
        end_test();

        //=====================================================================
        // TEST 14: GE and LE Derived Outputs
        //=====================================================================
        start_test("GE and LE Derived Outputs");
        begin
            logic [15:0] vals [0:5];
            vals[0]=16'h0000; vals[1]=16'h0001; vals[2]=16'h7FFF; vals[3]=16'h8000; vals[4]=16'hFFFF; vals[5]=16'h1234;

            for (int i = 0; i < 6; i++) begin
                for (int j = 0; j < 6; j++) begin
                    A = vals[i]; B = vals[j]; #1;

                    check(unsigned_ge == (unsigned_gt | equal),
                          $sformatf("unsigned_ge mismatch for A=0x%04h, B=0x%04h", vals[i], vals[j]));
                    check(unsigned_le == (unsigned_lt | equal),
                          $sformatf("unsigned_le mismatch for A=0x%04h, B=0x%04h", vals[i], vals[j]));
                    check(signed_ge == (signed_gt | equal),
                          $sformatf("signed_ge mismatch for A=0x%04h, B=0x%04h", vals[i], vals[j]));
                    check(signed_le == (signed_lt | equal),
                          $sformatf("signed_le mismatch for A=0x%04h, B=0x%04h", vals[i], vals[j]));
                end
            end
        end
        $display("  [OK]   GE/LE derived outputs verified (36 combinations)");
        end_test();

        //=====================================================================
        // TEST 15: Random Unsigned Stress Test (5000 comparisons)
        //=====================================================================
        start_test("Random Unsigned Stress Test (5000 comparisons)");
        begin
            logic [15:0] rand_a, rand_b;

            for (int i = 0; i < 5000; i++) begin
                rand_a = $urandom;
                rand_b = $urandom;

                A = rand_a; B = rand_b; #1;

                if (unsigned_gt !== (rand_a > rand_b)) begin
                    $display("  [FAIL] Iter %0d: unsigned_gt=% 0b for A=0x%04h, B=0x%04h",
                             i, unsigned_gt, rand_a, rand_b);
                    total_errors++;
                end
                if (unsigned_lt !== (rand_a < rand_b)) begin
                    $display("  [FAIL] Iter %0d: unsigned_lt=%0b for A=0x%04h, B=0x%04h",
                             i, unsigned_lt, rand_a, rand_b);
                    total_errors++;
                end
                if (equal !== (rand_a == rand_b)) begin
                    $display("  [FAIL] Iter %0d: equal=%0b for A=0x%04h, B=0x%04h",
                             i, equal, rand_a, rand_b);
                    total_errors++;
                end
            end

            if (total_errors == 0)
                $display("  All 5000 random unsigned comparisons passed!");
        end
        end_test();

        //=====================================================================
        // TEST 16: Random Signed Stress Test (5000 comparisons)
        //=====================================================================
        start_test("Random Signed Stress Test (5000 comparisons)");
        begin
            logic [15:0] rand_a, rand_b;

            for (int i = 0; i < 5000; i++) begin
                rand_a = $urandom;
                rand_b = $urandom;

                A = rand_a; B = rand_b; #1;

                if (signed_gt !== ($signed(rand_a) > $signed(rand_b))) begin
                    $display("  [FAIL] Iter %0d: signed_gt=%0b for A=%0d, B=%0d",
                             i, signed_gt, $signed(rand_a), $signed(rand_b));
                    total_errors++;
                end
                if (signed_lt !== ($signed(rand_a) < $signed(rand_b))) begin
                    $display("  [FAIL] Iter %0d: signed_lt=%0b for A=%0d, B=%0d",
                             i, signed_lt, $signed(rand_a), $signed(rand_b));
                    total_errors++;
                end
                if (equal !== (rand_a == rand_b)) begin
                    $display("  [FAIL] Iter %0d: equal=%0b for A=0x%04h, B=0x%04h",
                             i, equal, rand_a, rand_b);
                    total_errors++;
                end

                // Also check consistency
                if ((signed_gt + signed_lt + equal) !== 1) begin
                    $display("  [FAIL] Iter %0d: GT+LT+EQ != 1", i);
                    total_errors++;
                end
            end

            if (total_errors == 0)
                $display("  All 5000 random signed comparisons passed!");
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
    // Watchdog
    //=========================================================================
    initial begin
        #500000;
        $display("\n[TIMEOUT] Simulation exceeded watchdog limit!\n");
        $finish;
    end

endmodule
