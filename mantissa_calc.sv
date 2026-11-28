// This module is responsible for aligning the mantissas of the two operands 
// and performing the correct addition or subtraction based on their signs.
module mantissa_calc (
    input logic [8:0] exp_diff,
    input logic [23:0] mant_a,
    input logic [23:0] mant_b,
    input logic sign_exp_diff,
    input logic sa,
    input logic sb,
    output logic [27:0] result_mant
);

logic [23:0] mant_large, mant_small;

// Step 1: Identify which mantissa corresponds to the larger/smaller exponent
always_comb begin
    if (exp_diff == 9'b0) begin
        // If exponents are equal compare the actual mantissa values
        if (mant_a >= mant_b) begin
            mant_large = mant_a;
            mant_small = mant_b;
        end else begin
            mant_large = mant_b;
            mant_small = mant_a;
        end
    end
    else if (sign_exp_diff) begin 
        mant_large = mant_a;
        mant_small = mant_b;
    end else begin                
        mant_large = mant_b;
        mant_small = mant_a;
    end
end

logic [48:0] shifted_mant;
logic [23:0] aligned_small;
logic guard_bit, round_bit, sticky_bit;

// Step 2: Shift the smaller mantissa to align it with the larger one
always_comb begin
    // If the shift is excessively large all bits are shifted out
    if (exp_diff > 48) begin
        shifted_mant  = 49'b0;
        aligned_small = 24'b0;
        guard_bit     = 1'b0;
        round_bit     = 1'b0;
        // The sticky bit becomes 1 only if the original smaller number was not exactly zero
        sticky_bit    = |mant_small; 
    end 
    // Normal shift operation
    else begin
        shifted_mant  = {mant_small, 25'b0} >> exp_diff;
        aligned_small = shifted_mant[48:25];
        guard_bit     = shifted_mant[24];
        round_bit     = shifted_mant[23];
        // The sticky bit is an OR reduction of all remaining discarded bits
        sticky_bit    = |shifted_mant[22:0]; 
    end
end 

logic [26:0] final_large, final_small;

// Step 3: Append the Guard, Round, and Sticky bits to form 27-bit operands
always_comb begin
    final_large = {mant_large, 3'b000};
    final_small = {aligned_small, guard_bit, round_bit, sticky_bit};
end

// Step 4: Perform Addition or Subtraction based on the original signs
always_comb begin
    if (sa == sb) begin
        // Same signs -> Add the mantissas
        result_mant = final_large + final_small; 
    end else begin
        // Different signs -> Subtract the smaller from the larger
        result_mant = final_large - final_small; 
    end
end 

endmodule