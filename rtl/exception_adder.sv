import round_pkg::*; 

// This module handles all special cases (exceptions) such as Infinities, 
// Zeroes, Overflow, and Underflow, and sets the proper status flags
module exception_adder (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  round_t round,      
    input  logic overflow,
    input  logic underflow,
    input  logic inexact_bit,
    input  logic [31:0] z_calc,
    output logic [31:0] result,
    output logic zero_f,
    output logic inf_f,
    output logic nan_f,
    output logic tiny_f,
    output logic huge_f,
    output logic inexact_f
);

// Define categories for floating-point numbers
typedef enum logic [2:0] {
    ZERO,
    INF,
    NORM,
    MIN_NORM,
    MAX_NORM
} interp_t;

// Function to classify a number as Zero, Infinity, or Normal based on its exponent
function automatic interp_t num_interp(input logic [31:0] num);
    logic [7:0] exponent = num[30:23];
        
    if (exponent == 8'h00) begin
        return ZERO; 
    end else if (exponent == 8'hFF) begin
        return INF;  
    end else begin
        return NORM;
    end
endfunction

// Function to return the 31-bit magnitude (without sign) for special values
function automatic logic [30:0] z_num(input interp_t cat);
    case (cat)
        ZERO:     return 31'b0;
        INF:      return {8'hFF, 23'b0};
        MIN_NORM: return {8'h01, 23'b0};
        MAX_NORM: return {8'hFE, 23'h7FFFFF}; 
        default:  return 31'b0;
    endcase
endfunction

interp_t type_a, type_b;
logic sign_a, sign_b, sign_z;

always_comb begin
    // Initialize all flags to zero to prevent latches
    zero_f    = 1'b0;
    inf_f     = 1'b0;
    nan_f     = 1'b0;
    tiny_f    = 1'b0;
    huge_f    = 1'b0;
    inexact_f = 1'b0;
    result    = 32'b0; 

    // Extract categories and signs from the inputs
    type_a = num_interp(a);
    type_b = num_interp(b);
    sign_a = a[31];
    sign_b = b[31];
    sign_z = z_calc[31];

    // Handle operations based on operand types
    case ({type_a, type_b})
        {ZERO, ZERO}: begin
            // Zero + Zero = Zero
            result = {sign_z, z_num(ZERO)};
            zero_f = 1'b1;
        end
        {ZERO, INF}: begin
            // Zero + Infinity = Infinity
            result = {sign_b, z_num(INF)};
            inf_f  = 1'b1;
        end
        {INF, ZERO}: begin
            // Infinity + Zero = Infinity
            result = {sign_a, z_num(INF)};
            inf_f  = 1'b1;
        end
        {ZERO, NORM}: begin
            // Zero + Normal = Normal (return operand b)
            result = b;
        end
        {NORM, ZERO}: begin
            // Normal + Zero = Normal (return operand a)
            result = a;
        end
        {INF, INF}: begin
            // Infinity + Infinity
            if (sign_a != sign_b) begin
                // +Infinity and -Infinity results in Not-a-Number
                result = {1'b0, 8'hFF, 23'h400000}; 
                nan_f  = 1'b1;
            end else begin
                // Same signs result in Infinity
                result = {sign_a, z_num(INF)};
                inf_f  = 1'b1;
            end
        end
        {INF, NORM}: begin
            // Infinity + Normal = Infinity
            result = {sign_a, z_num(INF)};
            inf_f  = 1'b1;
        end
        {NORM, INF}: begin
            // Normal + Infinity = Infinity
            result = {sign_b, z_num(INF)};
            inf_f  = 1'b1;
        end
        {NORM, NORM}: begin
            // Normal + Normal -> Check for Overflow or Underflow
            if (overflow) begin
                // Result is too large
                huge_f = 1'b1;
                inexact_f = 1'b1;
                    
                // Determine if it becomes Infinity or Max-Normal based on rounding
                case (round)
                    IEEE_zero: begin
                        result = {sign_z, z_num(MAX_NORM)};
                    end
                    IEEE_pinf: begin
                        result = (!sign_z) ? {sign_z, z_num(INF)} : {sign_z, z_num(MAX_NORM)};
                        if (!sign_z) inf_f = 1'b1;
                    end
                    IEEE_ninf: begin
                        result = (sign_z) ? {sign_z, z_num(INF)} : {sign_z, z_num(MAX_NORM)};
                        if (sign_z) inf_f = 1'b1;
                    end
                    default: begin 
                        result = {sign_z, z_num(INF)};
                        inf_f  = 1'b1;
                    end
                endcase
            end
            else if (underflow) begin
                // Result is too small
                tiny_f = 1'b1;
                inexact_f = 1'b1;
                    
                // Determine if it becomes Zero or Min-Normal based on rounding
                case (round)
                    IEEE_near, IEEE_zero: begin
                        result = {sign_z, z_num(ZERO)};
                        zero_f = 1'b1;
                    end
                    IEEE_pinf: begin
                        result = (!sign_z) ? {sign_z, z_num(MIN_NORM)} : {sign_z, z_num(ZERO)};
                        if (sign_z) zero_f = 1'b1;
                    end
                    IEEE_ninf: begin
                        result = (sign_z) ? {sign_z, z_num(MIN_NORM)} : {sign_z, z_num(ZERO)};
                        if (!sign_z) zero_f = 1'b1;
                    end
                    near_maxMag: begin
                        result = {sign_z, z_num(MIN_NORM)};
                    end
                    default: begin
                        result = {sign_z, z_num(ZERO)};
                        zero_f = 1'b1;
                    end
                endcase
            end
            else begin
                // No exceptions
                if (z_calc[30:0] == 31'b0) begin
                    // Catch exact zero result and apply correct sign
                    result = (round == IEEE_ninf) ? 32'h80000000 : 32'h00000000;
                    zero_f = 1'b1;
                end else begin
                    // Standard Normal result
                    result = z_calc;
                    inexact_f = inexact_bit;
                end
            end
        end
        default: begin
            result = 32'b0;
        end
    endcase
end

endmodule