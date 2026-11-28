// ----------------------------------------------------------------------
// tb_adder.sv
// Reference testbench
// Use the code above (always_comb block) to habdle the exception cases on hardfloat
// ----------------------------------------------------------------------

`timescale 1ns/1ps

module tb_adder ();
    logic [31:0] result;        // result = a + b
    logic [7:0] status;         // Status bits for the result
    logic [31:0] a, b;
    logic [2:0] round;          // Rounding mode
    bit clk, resetn;            // Clock and reset signals

    // ------------------- Testbench variables -------------------
    int corner_tests = 0;
    int corner_errors = 0;
    int random_tests = 0;
    int random_errors = 0;
    
    // Flag to distinguish between Corner (1) and Random (0) tests for accurate logging
    logic is_corner;
    logic is_corner_q1, is_corner_q2; // Pipeline delay for the flag
    
    // Pipeline registers for the 2-cycle delay
    logic [31:0] expected_q1; 
    logic [31:0] expected_q2;

    // ------------------- Instantiate the DUT -------------------
    fp_adder_top DUT (
        .a(a),
        .b(b),
        .round(round),
        .clk(clk),
        .resetn(resetn),
        .result(result),
        .status(status)
    );
    
    // Bind the assertion modules directly to the DUT to monitor its behavior
    bind fp_adder_top test_status_bits status_bind (
        .status(status),
        .clk(clk)
    );

    bind fp_adder_top test_status_z_combinations z_comb_bind (
        .clk(clk),
        .status(status),
        .z(result),
        .a(a),
        .b(b)
    );

    // ------------------- Instantiate the hardfloat reference model -------------------
    logic [31:0] results_hf;    // The results_hf 32-bit floatinf point number (after the recoding in Hardfloat), will be translated to the results_ref
    logic [31:0] results_ref;   // This is the golden reference value to be compared with the DUT result
    logic [31:0] a_hf, b_hf;    // These will be the floating point 32-bit inputs to the Hardfloat rec modules

    // Step 1: Convert a_hf to 33-bit recoded Hardfloat format
    logic [32:0] a_rec;
    fNToRecFN #(8, 24) rec_a (
        .in(a_hf),
        .out(a_rec)
    );

    // Step 2: Convert b_hf to 33-bit recoded Hardfloat format
    logic [32:0] b_rec;
    fNToRecFN #(8, 24) rec_b (
        .in(b_hf),
        .out(b_rec)
    );

    // Step 3: Perform addition using Hardfloat reference (addRecFN)
    logic [32:0] result_rec;
    logic [4:0] hf_flags;
    
    addRecFN #(8, 24) hf_adder (
        .control(1'b0),               
        .subOp(1'b0),                 // 0 = Addition
        .a(a_rec),
        .b(b_rec),
        .roundingMode(round),         
        .out(result_rec),
        .exceptionFlags(hf_flags)
    );

    // Step 4: Convert 33-bit recoded result back to standard IEEE 32-bit format
    recFNToFN #(8, 24) post_hf (
        .in(result_rec),
        .out(results_hf)
    );

    // ------------------- Update the reference model inputs -------------------
    always_comb begin
        // Input Pre-processing
        // If 'a' is NaN (exp=255, mant!=0) => convert to Infinity
        if(a[30:23] == 8'hFF && |a[22:0]) begin
            a_hf = {a[31], 8'hFF, 23'b0};
        end
        // If 'a' is denorm (exp=0, mant!=0) => convert to Zero
        else if(a[30:23] == 8'h00 && |a[22:0]) begin
            a_hf = {a[31], 31'b0};
        end
        else begin
            a_hf = a;
        end

        // If 'b' is NaN (exp=255, mant!=0) => force convert to Infinity
        if(b[30:23] == 8'hFF && |b[22:0]) begin
            b_hf = {b[31], 8'hFF, 23'b0};
        end
        // If 'b' is denorm (exp=0, mant!=0) => force convert to Zero
        else if(b[30:23] == 8'h00 && |b[22:0]) begin
            b_hf = {b[31], 31'b0};
        end
        else begin
            b_hf = b;
        end

        // Output Post-processing
        // If result is denormal => clamp to Zero or Min Normal based on rounding mode
        if(results_hf[30:23] == 8'h00 && |results_hf[22:0]) begin
            if (round == 3'b001 || round == 3'b000 || (round == 3'b010 && !results_hf[31]) || (round == 3'b011 && results_hf[31]) || round == 3'b100)
                results_ref = {results_hf[31], 31'b0};
            else
                results_ref = {results_hf[31], 8'h01, 23'b0};
        end
        // If result is NaN => Match the DUT's exact internal NaN payload (7fc00000)
        else if(results_hf[30:23] == 8'hFF && |results_hf[22:0]) begin
            results_ref = 32'h7fc00000;
        end
        else begin
            results_ref = results_hf;
        end
    end

    // ------------------- Clock Generation -------------------
    always #5 clk = ~clk; // 10ns period

    // Registers to remember inputs and configuration for accurate error reporting
    logic [31:0] a_q1, a_q2, b_q1, b_q2;
    logic [2:0] round_q1, round_q2;

    // ------------------- Pipeline Synchronization -------------------
    // The DUT has a 2-cycle hardware latency. This block delays the reference model's expected result 
    // by exactly 2 clock cycles to align with the DUT's output
    always_ff @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            expected_q1 <= 32'b0; 
            expected_q2 <= 32'b0;
            a_q1 <= 32'b0; a_q2 <= 32'b0;
            b_q1 <= 32'b0; b_q2 <= 32'b0;
            round_q1 <= 3'b0; round_q2 <= 3'b0;
            is_corner_q1 <= 1'b0; is_corner_q2 <= 1'b0;
        end else begin
            expected_q1 <= results_ref; 
            expected_q2 <= expected_q1; 
            a_q1 <= a; a_q2 <= a_q1;
            b_q1 <= b; b_q2 <= b_q1;
            round_q1 <= round; round_q2 <= round_q1;
            is_corner_q1 <= is_corner; is_corner_q2 <= is_corner_q1; 
        end
    end

    // ------------------- Corner Case Generation -------------------
    typedef enum logic [3:0] {
        POS_ZERO, NEG_ZERO, POS_INF, NEG_INF,
        POS_NAN, NEG_NAN, POS_NORM, NEG_NORM,
        POS_DENORM, NEG_DENORM
    } corner_t;

    // Function to generate extreme/edge-case IEEE-754 values
    function automatic logic [31:0] gen_corner(corner_t c_type);
        logic [31:0] rand_val;
        logic [7:0]  rand_exp;
        rand_val = $urandom(); 
        
        case (c_type)
            POS_ZERO:   return 32'h00000000; 
            NEG_ZERO:   return 32'h80000000; 
            POS_INF:    return 32'h7F800000; 
            NEG_INF:    return 32'hFF800000; 
            
            POS_NAN:    return {1'b0, 8'hFF, rand_val[22:0] | 23'h1}; 
            NEG_NAN:    return {1'b1, 8'hFF, rand_val[22:0] | 23'h1}; 
            
            POS_NORM: begin 
                rand_exp = $urandom_range(1, 254);
                return {1'b0, rand_exp, rand_val[22:0]};     
            end
            NEG_NORM: begin 
                rand_exp = $urandom_range(1, 254);
                return {1'b1, rand_exp, rand_val[22:0]};     
            end
            
            POS_DENORM: return {1'b0, 8'h00, rand_val[22:0] | 23'h1}; 
            NEG_DENORM: return {1'b1, 8'h00, rand_val[22:0] | 23'h1}; 
            
            default: return 32'b0;
        endcase
    endfunction

    // ------------------- Automatic Checker -------------------
    // Compares the DUT output against the delayed golden reference 
    always @(negedge clk) begin
        if (resetn) begin
            logic is_result_zero;
            logic is_expected_zero;
            
            is_result_zero   = (result[30:0] == 31'b0);
            is_expected_zero = (expected_q2[30:0] == 31'b0);
            
            // Check equivalence (ignoring sign bit mismatch for exact zeros)
            if (!((is_result_zero && is_expected_zero) || (result === expected_q2))) begin
                $display("Error! [%s] Round: %3b | A: %h | B: %h", 
                          is_corner_q2 ? "CORNER" : "RANDOM", round_q2, a_q2, b_q2);
                $display("       Expected: %h | Got: %h", expected_q2, result);
                
                // Track errors separately
                if (is_corner_q2) corner_errors++;
                else              random_errors++;
            end
        end
    end
    
    // ------------------- Tasks for Stimulus -------------------
    // 1: Executes all 10x10 = 100 permutations of corner cases
    task automatic run_corner_tests(input int r_mode);
        is_corner = 1'b1;
        for (int i = 0; i < 10; i++) begin
            for (int j = 0; j < 10; j++) begin
                @(negedge clk);
                a = gen_corner(corner_t'(i));
                b = gen_corner(corner_t'(j));
                corner_tests++;
            end
        end
    endtask

    // 2: Executes completely random inputs for extensive datapath verification
    task automatic run_random_tests(input int r_mode);
        is_corner = 1'b0;
        for (int i = 0; i < 10000; i++) begin
            @(negedge clk);
            a = $urandom(); 
            b = $urandom();
            random_tests++;
        end
    endtask

    // -------------------  Stimulus -------------------
    initial begin
        // Step 1: Initialization and Reset
        clk = 0;
        resetn = 0;
        a = 32'b0;
        b = 32'b0;
        round = 3'b000;
        
        corner_tests = 0;
        corner_errors = 0;
        random_tests = 0;
        random_errors = 0;
        
        // Wait 2 cycles to ensure clean startup then release reset
        #20 resetn = 1; 
        
        // Step 2: Run sequential test suites for all 5 rounding modes
        for (int r = 0; r < 5; r++) begin
            @(negedge clk);
            round = r; 
            
            run_corner_tests(r);
            run_random_tests(r);
            
            // Flush the pipeline before switching to the next rounding mode
            repeat(3) @(negedge clk);
        end
        
        // Step 3: Print Final Statistics and Coverage
        $display("\n------------------------------------------");
        $display(" END OF SIMULATION");
        $display("------------------------------------------");
        $display(" [CORNER CASES]");
        $display(" Total Test         : %0d", corner_tests);
        $display(" Success            : %0d", corner_tests - corner_errors);
        $display(" Error              : %0d", corner_errors);
        $display(" Success Rate       : %0d%%", ((corner_tests - corner_errors) * 100) / corner_tests);

        $display("------------------------------------------");
        $display(" [RANDOM CASES]");
        $display(" Total Test         : %0d", random_tests);
        $display(" Success            : %0d", random_tests - random_errors);
        $display(" Error              : %0d", random_errors);
        $display(" Success Rate       : %0d%%", ((random_tests - random_errors) * 100) / random_tests);
        
        $display("------------------------------------------");
        $display(" [TOTAL]");
        $display(" Test             : %0d", corner_tests + random_tests);
        $display(" Error            : %0d", corner_errors + random_errors);
        $display("------------------------------------------\n");
        
        $stop; 
    end

endmodule