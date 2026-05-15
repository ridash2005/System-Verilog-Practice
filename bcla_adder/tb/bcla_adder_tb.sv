//=============================================================================
// Testbench: bcla_adder_tb
// Description: Extensive verification for the 16-bit Block Carry Lookahead Adder.
//
// Test Plan:
//   Test 1  - Basic Addition (0+0, 0+1, 1+0, 1+1)
//   Test 2  - Carry-In Functionality
//   Test 3  - All Zeros and All Ones
//   Test 4  - Powers of Two
//   Test 5  - Carry Propagation across Block Boundaries
//   Test 6  - Full Carry Chain (0xFFFF + 1)
//   Test 7  - Maximum Unsigned Values
//   Test 8  - Signed Positive Overflow Detection
//   Test 9  - Signed Negative Overflow Detection
//   Test 10 - No Overflow Cases (no false positives)
//   Test 11 - Subtraction via 2's Complement (A + ~B + 1)
//   Test 12 - Alternating Bit Patterns
//   Test 13 - Walking Ones
//   Test 14 - Block Boundary Stress (carries crossing 4-bit boundaries)
//   Test 15 - Random Stress Test (5000 additions)
//
// Author: Rickarya Das
// License: MIT
// Date:   2026-02-21
//=============================================================================

`timescale 1ns / 1ps

module bcla_adder_tb;

    //=========================================================================
    // DUT Signals
    //=========================================================================
    logic [15:0] A, B, S;
    logic        cin, cout, overflow;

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
    bcla_adder dut (
        .A        (A),
        .B        (B),
        .cin      (cin),
        .S        (S),
        .cout     (cout),
        .overflow (overflow)
    );

    //=========================================================================
    // VCD Dump
    //=========================================================================
    initial begin
        $dumpfile("bcla_adder_tb.vcd");
        $dumpvars(0, bcla_adder_tb);
    end

    //=========================================================================
    // Reference Model
    //=========================================================================
    function automatic logic [16:0] ref_add(
        input logic [15:0] a,
        input logic [15:0] b,
        input logic        c
    );
        return {1'b0, a} + {1'b0, b} + {16'b0, c};
    endfunction

    function automatic logic ref_overflow(
        input logic [15:0] a,
        input logic [15:0] b,
        input logic [15:0] s
    );
        return (a[15] == b[15]) && (s[15] != a[15]);
    endfunction

    //=========================================================================
    // Helper Tasks
    //=========================================================================

    // Check one addition: A + B + cin
    task automatic check_add(
        input logic [15:0] a_val,
        input logic [15:0] b_val,
        input logic        cin_val,
        input string       label
    );
        logic [16:0] expected;
        logic        exp_cout;
        logic [15:0] exp_sum;
        logic        exp_ovf;

        A   = a_val;
        B   = b_val;
        cin = cin_val;
        #10;  // Combinational delay

        expected = ref_add(a_val, b_val, cin_val);
        exp_sum  = expected[15:0];
        exp_cout = expected[16];
        exp_ovf  = ref_overflow(a_val, b_val, exp_sum);

        if (S !== exp_sum) begin
            $display("  [FAIL] %s: Sum mismatch. 0x%04h + 0x%04h + %0b = got 0x%04h, expected 0x%04h",
                     label, a_val, b_val, cin_val, S, exp_sum);
            total_errors++;
        end

        if (cout !== exp_cout) begin
            $display("  [FAIL] %s: Cout mismatch. 0x%04h + 0x%04h + %0b : got cout=%0b, expected %0b",
                     label, a_val, b_val, cin_val, cout, exp_cout);
            total_errors++;
        end

        if (overflow !== exp_ovf) begin
            $display("  [FAIL] %s: Overflow mismatch. 0x%04h + 0x%04h + %0b : got ovf=%0b, expected %0b",
                     label, a_val, b_val, cin_val, overflow, exp_ovf);
            total_errors++;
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
        $display("\n");
        $display("###################################################################");
        $display("#                                                                 #");
        $display("#     BLOCK CARRY LOOKAHEAD ADDER (BCLA) - VERIFICATION SUITE     #");
        $display("#     Width = 16 bits,  4 CLA blocks x 4 bits each                #");
        $display("#                                                                 #");
        $display("###################################################################");

        //=====================================================================
        // TEST 1: Basic Addition
        //=====================================================================
        start_test("Basic Addition");
        check_add(16'h0000, 16'h0000, 1'b0, "0 + 0");
        check_add(16'h0000, 16'h0001, 1'b0, "0 + 1");
        check_add(16'h0001, 16'h0000, 1'b0, "1 + 0");
        check_add(16'h0001, 16'h0001, 1'b0, "1 + 1");
        check_add(16'h0005, 16'h0003, 1'b0, "5 + 3");
        check_add(16'h00FF, 16'h0001, 1'b0, "255 + 1");
        check_add(16'h1234, 16'h5678, 1'b0, "0x1234 + 0x5678");
        $display("  [OK]   All basic additions correct");
        end_test();

        //=====================================================================
        // TEST 2: Carry-In Functionality
        //=====================================================================
        start_test("Carry-In Functionality");
        check_add(16'h0000, 16'h0000, 1'b1, "0 + 0 + 1");
        check_add(16'h0001, 16'h0001, 1'b1, "1 + 1 + 1");
        check_add(16'h00FF, 16'h0000, 1'b1, "0xFF + 0 + 1");
        check_add(16'hFFFF, 16'h0000, 1'b1, "0xFFFF + 0 + 1");
        check_add(16'hFFFF, 16'hFFFF, 1'b1, "0xFFFF + 0xFFFF + 1");
        $display("  [OK]   All carry-in cases correct");
        end_test();

        //=====================================================================
        // TEST 3: All Zeros and All Ones
        //=====================================================================
        start_test("All Zeros and All Ones");
        check_add(16'h0000, 16'h0000, 1'b0, "0x0000 + 0x0000");
        check_add(16'hFFFF, 16'h0000, 1'b0, "0xFFFF + 0x0000");
        check_add(16'h0000, 16'hFFFF, 1'b0, "0x0000 + 0xFFFF");
        check_add(16'hFFFF, 16'hFFFF, 1'b0, "0xFFFF + 0xFFFF");
        $display("  [OK]   All zeros/ones cases correct");
        end_test();

        //=====================================================================
        // TEST 4: Powers of Two
        //=====================================================================
        start_test("Powers of Two");
        for (int i = 0; i < 16; i++) begin
            check_add(16'h0001 << i, 16'h0001 << i, 1'b0,
                      $sformatf("2^%0d + 2^%0d", i, i));
        end
        // Add consecutive powers
        check_add(16'h0001, 16'h0002, 1'b0, "1 + 2");
        check_add(16'h0004, 16'h0008, 1'b0, "4 + 8");
        check_add(16'h0100, 16'h0200, 1'b0, "256 + 512");
        $display("  [OK]   All powers-of-two cases correct");
        end_test();

        //=====================================================================
        // TEST 5: Carry Propagation across Block Boundaries
        //=====================================================================
        start_test("Carry Propagation across Block Boundaries");

        // Carry from block 0 → block 1 (bit 3 → bit 4)
        check_add(16'h000F, 16'h0001, 1'b0, "0x000F + 1 (block 0→1 boundary)");

        // Carry from block 1 → block 2 (bit 7 → bit 8)
        check_add(16'h00FF, 16'h0001, 1'b0, "0x00FF + 1 (block 1→2 boundary)");

        // Carry from block 2 → block 3 (bit 11 → bit 12)
        check_add(16'h0FFF, 16'h0001, 1'b0, "0x0FFF + 1 (block 2→3 boundary)");

        // Carry through all blocks
        check_add(16'hFFFF, 16'h0001, 1'b0, "0xFFFF + 1 (through all blocks)");

        // Carry originating in middle blocks
        check_add(16'h0FF0, 16'h0010, 1'b0, "0x0FF0 + 0x0010 (block 1→2)");
        check_add(16'hF000, 16'h1000, 1'b0, "0xF000 + 0x1000 (block 3 cout)");

        $display("  [OK]   All block boundary carry cases correct");
        end_test();

        //=====================================================================
        // TEST 6: Full Carry Chain (maximum ripple equivalent)
        //=====================================================================
        start_test("Full Carry Chain");

        // 0xFFFF + 1 = 0x10000 (carry out, sum = 0)
        check_add(16'hFFFF, 16'h0001, 1'b0, "0xFFFF + 0x0001");
        A = 16'hFFFF; B = 16'h0001; cin = 1'b0; #10;
        check(S == 16'h0000, $sformatf("Sum should be 0x0000, got 0x%04h", S));
        check(cout == 1'b1,  "Carry out should be 1");

        // 0x7FFF + 0x7FFF = 0xFFFE (no carry out)
        check_add(16'h7FFF, 16'h7FFF, 1'b0, "0x7FFF + 0x7FFF");

        // Long carry with cin
        check_add(16'hFFFF, 16'h0000, 1'b1, "0xFFFF + 0 + cin=1");
        A = 16'hFFFF; B = 16'h0000; cin = 1'b1; #10;
        check(S == 16'h0000, $sformatf("Sum should be 0x0000, got 0x%04h", S));
        check(cout == 1'b1,  "Carry out should be 1");

        $display("  [OK]   Full carry chain verified");
        end_test();

        //=====================================================================
        // TEST 7: Maximum Unsigned Values
        //=====================================================================
        start_test("Maximum Unsigned Values");
        check_add(16'hFFFF, 16'hFFFF, 1'b0, "0xFFFF + 0xFFFF");
        A = 16'hFFFF; B = 16'hFFFF; cin = 1'b0; #10;
        check(S == 16'hFFFE, $sformatf("Sum should be 0xFFFE, got 0x%04h", S));
        check(cout == 1'b1,  "Carry out should be 1");

        check_add(16'hFFFF, 16'hFFFF, 1'b1, "0xFFFF + 0xFFFF + 1");
        A = 16'hFFFF; B = 16'hFFFF; cin = 1'b1; #10;
        check(S == 16'hFFFF, $sformatf("Sum should be 0xFFFF, got 0x%04h", S));
        check(cout == 1'b1,  "Carry out should be 1");

        $display("  [OK]   Maximum unsigned values correct");
        end_test();

        //=====================================================================
        // TEST 8: Signed Positive Overflow
        //=====================================================================
        start_test("Signed Positive Overflow Detection");

        // 0x7FFF + 0x0001 = 0x8000 → positive overflow!
        check_add(16'h7FFF, 16'h0001, 1'b0, "32767 + 1 (overflow)");
        A = 16'h7FFF; B = 16'h0001; cin = 1'b0; #10;
        check(overflow == 1'b1, "Should detect positive overflow");

        // 0x4000 + 0x4000 = 0x8000 → positive overflow!
        check_add(16'h4000, 16'h4000, 1'b0, "16384 + 16384 (overflow)");
        A = 16'h4000; B = 16'h4000; cin = 1'b0; #10;
        check(overflow == 1'b1, "Should detect positive overflow");

        // 0x7FFF + 0x7FFF = 0xFFFE → positive overflow!
        check_add(16'h7FFF, 16'h7FFF, 1'b0, "32767 + 32767 (overflow)");
        A = 16'h7FFF; B = 16'h7FFF; cin = 1'b0; #10;
        check(overflow == 1'b1, "Should detect positive overflow");

        $display("  [OK]   Positive overflow detection correct");
        end_test();

        //=====================================================================
        // TEST 9: Signed Negative Overflow
        //=====================================================================
        start_test("Signed Negative Overflow Detection");

        // 0x8000 + 0x8000 = 0x0000 → negative overflow!
        // (-32768) + (-32768) wraps to 0
        check_add(16'h8000, 16'h8000, 1'b0, "-32768 + -32768 (overflow)");
        A = 16'h8000; B = 16'h8000; cin = 1'b0; #10;
        check(overflow == 1'b1, "Should detect negative overflow");

        // 0x8000 + 0xFFFF = 0x7FFF → negative overflow!
        // (-32768) + (-1) = -32769, wraps to 0x7FFF
        check_add(16'h8000, 16'hFFFF, 1'b0, "-32768 + -1 (overflow)");
        A = 16'h8000; B = 16'hFFFF; cin = 1'b0; #10;
        check(overflow == 1'b1, "Should detect negative overflow");

        $display("  [OK]   Negative overflow detection correct");
        end_test();

        //=====================================================================
        // TEST 10: No Overflow Cases (no false positives)
        //=====================================================================
        start_test("No Overflow (false positive check)");

        // Positive + Negative → never overflows
        check_add(16'h7FFF, 16'hFFFF, 1'b0, "32767 + -1 (no overflow)");
        A = 16'h7FFF; B = 16'hFFFF; cin = 1'b0; #10;
        check(overflow == 1'b0, "Should NOT detect overflow (mixed signs)");

        // Negative + Positive → never overflows
        check_add(16'h8000, 16'h0001, 1'b0, "-32768 + 1 (no overflow)");
        A = 16'h8000; B = 16'h0001; cin = 1'b0; #10;
        check(overflow == 1'b0, "Should NOT detect overflow (mixed signs)");

        // Small positive + small positive → no overflow
        check_add(16'h0100, 16'h0200, 1'b0, "256 + 512 (no overflow)");
        A = 16'h0100; B = 16'h0200; cin = 1'b0; #10;
        check(overflow == 1'b0, "Should NOT detect overflow (small values)");

        // Small negative + small negative → no overflow
        check_add(16'hFF00, 16'hFE00, 1'b0, "-256 + -512 (no overflow)");
        A = 16'hFF00; B = 16'hFE00; cin = 1'b0; #10;
        check(overflow == 1'b0, "Should NOT detect overflow (small negative)");

        $display("  [OK]   No false overflow triggers");
        end_test();

        //=====================================================================
        // TEST 11: Subtraction via 2's Complement (A - B = A + ~B + 1)
        //=====================================================================
        start_test("Subtraction via 2's Complement");

        // 10 - 3 = 7
        check_add(16'h000A, ~16'h0003, 1'b1, "10 - 3 = 7");
        A = 16'h000A; B = ~16'h0003; cin = 1'b1; #10;
        check(S == 16'h0007, $sformatf("10-3: expected 7, got %0d", $signed(S)));

        // 100 - 100 = 0
        check_add(16'h0064, ~16'h0064, 1'b1, "100 - 100 = 0");
        A = 16'h0064; B = ~16'h0064; cin = 1'b1; #10;
        check(S == 16'h0000, $sformatf("100-100: expected 0, got %0d", $signed(S)));

        // 0 - 1 = -1 (0xFFFF)
        check_add(16'h0000, ~16'h0001, 1'b1, "0 - 1 = -1");
        A = 16'h0000; B = ~16'h0001; cin = 1'b1; #10;
        check(S == 16'hFFFF, $sformatf("0-1: expected 0xFFFF, got 0x%04h", S));

        // 5 - 10 = -5 (0xFFFB)
        check_add(16'h0005, ~16'h000A, 1'b1, "5 - 10 = -5");
        A = 16'h0005; B = ~16'h000A; cin = 1'b1; #10;
        check(S == 16'hFFFB, $sformatf("5-10: expected 0xFFFB, got 0x%04h", S));

        $display("  [OK]   Subtraction via 2's complement correct");
        end_test();

        //=====================================================================
        // TEST 12: Alternating Bit Patterns
        //=====================================================================
        start_test("Alternating Bit Patterns");
        check_add(16'hAAAA, 16'h5555, 1'b0, "0xAAAA + 0x5555");
        A = 16'hAAAA; B = 16'h5555; cin = 1'b0; #10;
        check(S    == 16'hFFFF, $sformatf("Expected 0xFFFF, got 0x%04h", S));
        check(cout == 1'b0,     "Cout should be 0");

        check_add(16'hAAAA, 16'h5555, 1'b1, "0xAAAA + 0x5555 + 1");
        A = 16'hAAAA; B = 16'h5555; cin = 1'b1; #10;
        check(S    == 16'h0000, $sformatf("Expected 0x0000, got 0x%04h", S));
        check(cout == 1'b1,     "Cout should be 1");

        check_add(16'hAAAA, 16'hAAAA, 1'b0, "0xAAAA + 0xAAAA");
        check_add(16'h5555, 16'h5555, 1'b0, "0x5555 + 0x5555");

        $display("  [OK]   Alternating patterns correct");
        end_test();

        //=====================================================================
        // TEST 13: Walking Ones
        //=====================================================================
        start_test("Walking Ones");
        for (int i = 0; i < 16; i++) begin
            check_add(16'h0001 << i, 16'h0001 << i, 1'b0,
                      $sformatf("Walking 1 at bit %0d", i));
        end
        $display("  [OK]   All walking-one positions correct");
        end_test();

        //=====================================================================
        // TEST 14: Block Boundary Stress
        //=====================================================================
        start_test("Block Boundary Stress");

        // Generate carry at every block boundary simultaneously
        check_add(16'h000F, 16'h000F, 1'b0, "Block0 carry gen: 0xF + 0xF");
        check_add(16'h00F0, 16'h00F0, 1'b0, "Block1 carry gen: 0xF0 + 0xF0");
        check_add(16'h0F00, 16'h0F00, 1'b0, "Block2 carry gen: 0xF00 + 0xF00");
        check_add(16'hF000, 16'hF000, 1'b0, "Block3 carry gen: 0xF000 + 0xF000");

        // Carry must propagate through all blocks
        check_add(16'h0001, 16'hFFFF, 1'b0, "1 + 0xFFFF (propagate all)");
        check_add(16'h8001, 16'h7FFF, 1'b0, "0x8001 + 0x7FFF (propagate all)");

        // One block generates, others propagate
        check_add(16'hFFF1, 16'h000F, 1'b0, "0xFFF1 + 0xF: generate in B0, propagate B1-B3");
        check_add(16'hFF1F, 16'h00F0, 1'b0, "0xFF1F + 0xF0: generate in B1, propagate B2-B3");

        $display("  [OK]   Block boundary stress cases correct");
        end_test();

        //=====================================================================
        // TEST 15: Random Stress Test (5000 additions)
        //=====================================================================
        start_test("Random Stress Test (5000 additions)");

        begin
            logic [15:0]  rand_a, rand_b;
            logic         rand_cin;
            logic [16:0]  expected;

            for (int i = 0; i < 5000; i++) begin
                rand_a   = $urandom;
                rand_b   = $urandom;
                rand_cin = $urandom_range(0, 1);

                A   = rand_a;
                B   = rand_b;
                cin = rand_cin;
                #1;  // Combinational settle

                expected = ref_add(rand_a, rand_b, rand_cin);

                if (S !== expected[15:0]) begin
                    $display("  [FAIL] Iter %0d: 0x%04h + 0x%04h + %0b: sum=0x%04h, expected 0x%04h",
                             i, rand_a, rand_b, rand_cin, S, expected[15:0]);
                    total_errors++;
                end

                if (cout !== expected[16]) begin
                    $display("  [FAIL] Iter %0d: cout=%0b, expected %0b",
                             i, cout, expected[16]);
                    total_errors++;
                end

                if (overflow !== ref_overflow(rand_a, rand_b, S)) begin
                    $display("  [FAIL] Iter %0d: overflow=%0b, expected %0b",
                             i, overflow, ref_overflow(rand_a, rand_b, S));
                    total_errors++;
                end
            end

            if (total_errors == 0)
                $display("  All 5000 random additions passed!");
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
