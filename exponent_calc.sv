// This module calculates the difference between the two exponents to align 
// the mantissas, and identifies the maximum exponent for the preliminary result
module exponent_calc (
    input logic [7:0] Ea,
    input logic [7:0] Eb,
    output logic [7:0] max_exp,
    output logic [8:0] exp_diff,
    output logic sign_exp_diff // 1 if Ea is greater than Eb, else 0
);

// Determine which exponent is larger
assign sign_exp_diff = (Ea > Eb) ? 1'b1 : 1'b0;

// Pass the larger exponent to the output
assign max_exp = (Ea > Eb) ? Ea : Eb;

// Calculate the absolute difference between the two exponents
assign exp_diff = (Ea > Eb) ? (Ea - Eb) : (Eb - Ea);

endmodule