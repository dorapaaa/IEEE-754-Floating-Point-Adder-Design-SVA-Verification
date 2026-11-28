import round_pkg::*;

// Main module for the Floating-Point Adder.
// It instantiates and connects all the sub-modules required for the 
// addition/subtraction datapath, including exception handling
module fp_adder (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  round_t      round,
    output logic [31:0] z,
    output logic [7:0]  status
);

logic sign_z;
logic [7:0] max_exp;
logic [8:0] exp_diff, norm_exp;
logic sign_exp_diff;
logic [27:0] result_mant;
logic [26:0] norm_mant;
logic [24:0] round_mant;
logic inexact_bit, overflow, underflow;
logic [31:0] z_calc;

logic zero_f, inf_f, nan_f, tiny_f, huge_f, inexact_f;

// Step 1: Sign Calculation and Magnitude Comparison
logic [30:0] mag_a, mag_b;
always_comb begin
    // Treat denormals as exact zeroes for magnitude comparison (IEEE Compliance 0)
    mag_a = (a[30:23] == 8'h00) ? 31'b0 : a[30:0];
    mag_b = (b[30:23] == 8'h00) ? 31'b0 : b[30:0];
    
    // Determine the sign of the result based on the operands
    if (a[31] == b[31]) begin
        sign_z = a[31];
    end else begin
        if (mag_a > mag_b) begin
            sign_z = a[31];
        end else if (mag_a < mag_b) begin
            sign_z = b[31];
        end else begin
            // Complete cancellation
            // Result is +0, unless rounding mode is round towards -Infinity
            sign_z = (round == IEEE_ninf) ? 1'b1 : 1'b0;
        end
    end
end

// Step 2: Exponent Calculation
exponent_calc exp_inst (
    .Ea(a[30:23]),
    .Eb(b[30:23]),
    .max_exp(max_exp),
    .exp_diff(exp_diff),
    .sign_exp_diff(sign_exp_diff)
);

// Step 3: Mantissa Alignment and Addition/Subtraction
logic [23:0] mant_a_full, mant_b_full;

// Append the hidden '1' bit for normal numbers 
// Denormals are treated as zero (0.0...)
assign mant_a_full = (a[30:23] == 8'h00) ? 24'b0 : {1'b1, a[22:0]}; 
assign mant_b_full = (b[30:23] == 8'h00) ? 24'b0 : {1'b1, b[22:0]};

mantissa_calc mant_inst (
    .exp_diff(exp_diff),
    .mant_a(mant_a_full),
    .mant_b(mant_b_full),
    .sign_exp_diff(sign_exp_diff),
    .sa(a[31]),
    .sb(b[31]),
    .result_mant(result_mant)
);

// Step 4: Normalization
norm_adder norm_inst (
    .max_exp(max_exp),
    .result_mant(result_mant),
    .norm_exp(norm_exp),
    .norm_mant(norm_mant)
);

// Step 5: Rounding
round_adder round_inst (
    .round(round),
    .norm_mant(norm_mant),
    .z_sign(sign_z),
    .round_mant(round_mant),
    .inexact_bit(inexact_bit)
);

// Step 6: Post-Round Normalization and Overflow/Underflow Detection
logic [7:0] final_exp;
logic [22:0] final_mantissa;
    
always_comb begin
    // Check if rounding caused a carry-out that requires an extra right shift
    if (round_mant[24]) begin
        final_mantissa = round_mant[23:1];
        final_exp = norm_exp[7:0] + 1'b1;       
    end else begin
        final_mantissa = round_mant[22:0];
        final_exp = norm_exp[7:0];
    end
    
    // Overflow occurs if the exponent exceeds 254 (0xFE)    
    overflow  = (final_exp >= 8'hFF);
    
    // Underflow occurs if the preliminary exponent goes below 1
    underflow = norm_exp[8] || (norm_exp == 9'h00 && result_mant != 28'b0); 
        
    // Assemble the preliminary calculated result
    if (final_exp == 8'h00 && final_mantissa == 23'b0) begin
        z_calc = (round == IEEE_ninf) ? 32'h80000000 : 32'h00000000;
    end else begin
        z_calc = {sign_z, final_exp[7:0], final_mantissa};
    end
end

// Step 7: Exception Handling
// Evaluates corner cases and overrides z_calc if necessary
exception_adder exc_inst (
    .a(a),
    .b(b),
    .round(round),
    .overflow(overflow),
    .underflow(underflow),
    .inexact_bit(inexact_bit),
    .z_calc(z_calc),
    .result(z),
    .zero_f(zero_f),
    .inf_f(inf_f),
    .nan_f(nan_f),
    .tiny_f(tiny_f),
    .huge_f(huge_f),
    .inexact_f(inexact_f)
);

// Step 8: Status Bus Assignment
// Assemble the 8-bit status flag bus according to Table 3 specifications
assign status = {1'b0 , 1'b0 , inexact_f, huge_f, tiny_f, nan_f, inf_f, zero_f};

endmodule