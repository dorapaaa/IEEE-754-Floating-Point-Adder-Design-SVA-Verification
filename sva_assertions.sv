// ----------------------------------------------------------------------
// sva_assertions.sv
// Unified SVA file containing both requested assertion modules
// This file verifies the correct behavior of the status flags
// ----------------------------------------------------------------------

// Part 1: Immediate Assertions
// Checks that mutually exclusive status flags are never asserted together
module test_status_bits(input logic [7:0] status, input logic clk);
    
    always_comb begin
        // The $isunknown check prevents false errors at Time 0ps before the signals are properly initialized
        if (!$isunknown(status)) begin
            // A number cannot be Zero and Infinity, NaN, or Huge at the same time
            assert_zero_not_inf:  assert(!(status[0] && status[1])) else $error("Zero and Inf flags are mutually exclusive");
            assert_zero_not_nan:  assert(!(status[0] && status[2])) else $error("Zero and NaN flags are mutually exclusive");
            assert_zero_not_huge: assert(!(status[0] && status[4])) else $error("Zero and Huge flags are mutually exclusive");
            // Infinity cannot be a NaN or a Tiny (Denormal/Zero) number
            assert_inf_not_nan:   assert(!(status[1] && status[2])) else $error("Inf and NaN flags are mutually exclusive");
            assert_inf_not_tiny:  assert(!(status[1] && status[3])) else $error("Inf and Tiny flags are mutually exclusive");
            // A Not-a-Number (NaN) cannot be Tiny or Huge
            assert_nan_not_tiny:  assert(!(status[2] && status[3])) else $error("NaN and Tiny flags are mutually exclusive");
            assert_nan_not_huge:  assert(!(status[2] && status[4])) else $error("NaN and Huge flags are mutually exclusive");
            // A number cannot be both excessively small (Tiny) and excessively large (Huge)
            assert_tiny_not_huge: assert(!(status[3] && status[4])) else $error("Tiny and Huge flags are mutually exclusive");
        end
    end
endmodule

// Part 2: Concurrent Assertions
// Verifies the correct output payload (z) or input history (a, b) whenever a specific status flag is raised
module test_status_z_combinations(
    input logic clk,
    input logic [7:0] status,
    input logic [31:0] z, a, b
);
    // ZERO FLAG: If result is Zero, the exponent bits must be all 0s (0x00)
    assert_zero_exp: assert property (@(posedge clk) 
        status[0] |-> (z[30:23] == 8'h00)
    );
    // INF FLAG: If result is Infinity, the exponent bits must be all 1s (0xFF)
    assert_inf_exp: assert property (@(posedge clk) 
        status[1] |-> (z[30:23] == 8'hFF)
    );
    // 3. NAN FLAG: If result is NaN, check the pipeline history 2 cycles ago
    // inputs 'a' and 'b' must have been Infinities (exp = 0xFF) with opposite signs (+Inf and -Inf)
    assert_nan_history: assert property (@(posedge clk) 
        status[2] |-> 
        ($past(a[30:23], 2) == 8'hFF) && 
        ($past(b[30:23], 2) == 8'hFF) && 
        ($past(a[31], 2) != $past(b[31], 2))
    );
    // 4. HUGE FLAG: If an overflow occurred (Huge), the result must be capped 
    // either to Infinity (exp = 0xFF) or to Max Normal (exp = 0xFE, mantissa = 0x7FFFFF)
    assert_huge_val: assert property (@(posedge clk) 
        status[4] |-> 
        (z[30:23] == 8'hFF) || 
        (z[30:23] == 8'hFE && z[22:0] == 23'h7FFFFF)
    );
endmodule