// This module normalizes the 28-bit mantissa result from the addition/subtraction 
// to ensure it follows the IEEE-754 format (1.xxx...) and adjusts the exponent accordingly
module norm_adder (
    input  logic [7:0]  max_exp,
    input  logic [27:0] result_mant,
    output logic [8:0]  norm_exp,
    output logic [26:0] norm_mant
);
logic [4:0] leading_zeroes;

// Instantiate the Leading Zero Counter to calculate the required left shifts
lzc lzc_inst (
    .result(result_mant),
    .leading_zeroes(leading_zeroes) 
);

always_comb begin
    // Case 1: The result is exactly zero
    if (result_mant == 28'b0) begin
        norm_mant = 27'b0;
        norm_exp  = 9'b0;
    end
    // Case 2: Mantissa overflow (e.g., 1x.xxx)
    // Requires a right shift of 1 position and an exponent increment
    else if (result_mant[27]) begin 
        norm_mant = result_mant[27:1];
        norm_exp  = max_exp + 1'b1;
          
        // Calculate again the sticky bit by OR-ing the discarded LSBs
        norm_mant[0] = result_mant[1] | result_mant[0];
    end
    // Case 3: Mantissa is smaller than 1 (e.g., 0.xxx)
    // Requires a left shift to bring the first '1' to the MSB position
    else if (result_mant[26] == 1'b0) begin 
        norm_mant = result_mant[26:0] << (leading_zeroes - 1);
        norm_exp  = max_exp - (leading_zeroes - 1);
    end
    // Case 4: Mantissa is already normalized (1.xxx)
    // No shifts are required
    else begin 
        norm_mant = result_mant[26:0];
        norm_exp  = {1'b0, max_exp};
    end
end

endmodule