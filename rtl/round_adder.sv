import round_pkg::*; 

// This module evaluates the Guard, Round, and Sticky bits and applies 
// the specified rounding mode to calculate the final mantissa
module round_adder (
    input  round_t      round,     
    input  logic [26:0] norm_mant, // 27-bit normalized mantissa (24-bit + G,R,S)
    input  logic        z_sign,    
    output logic [24:0] round_mant, // 25-bit rounded mantissa (allows for overflow)
    output logic        inexact_bit
);

logic guard, round_b, sticky;
logic [23:0] main_mantissa;
logic round_up; 

always_comb begin
    // Extract the Guard, Round, and Sticky bits from the 3 LSBs
    guard   = norm_mant[2];
    round_b = norm_mant[1];
    sticky  = norm_mant[0];

    // The main 24-bit mantissa before rounding
    main_mantissa = norm_mant[26:3];
     
    // If any discarded bit is 1, the result is inexact
    inexact_bit = guard | round_b | sticky; 

    // Default: Do not add 1	 
    round_up = 1'b0;
    
    // Evaluate rounding conditions based on the selected mode
    case (round)
        IEEE_near: begin
            // Round to nearest, tie-breaking to even
            if (guard && (round_b || sticky)) begin
                round_up = 1'b1;
            end else if (guard && !round_b && !sticky) begin
                // Tie case: round up only if the current LSB is 1 (make it even)
                round_up = main_mantissa[0];
            end
        end
          
        IEEE_zero: begin
            // Round towards zero
            round_up = 1'b0;
        end
          
        IEEE_ninf: begin
            // Round towards negative infinity
            if (z_sign && inexact_bit) round_up = 1'b1;
        end
          
        IEEE_pinf: begin
            // Round towards positive infinity
            if (!z_sign && inexact_bit) round_up = 1'b1;
        end
          
        near_maxMag: begin
            // Round to nearest, tie-breaking to maximum magnitude
            if (guard) round_up = 1'b1;
        end
          
        default: round_up = 1'b0;
    endcase
     
    // Apply the computed rounding bit to the main mantissa
    round_mant = main_mantissa + round_up;
end

endmodule