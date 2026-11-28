// This module counts the number of leading zeroes in a 28-bit input.
// It is used by the normalization module to determine how many left shifts are needed
module lzc (
    input logic [27:0] result,
	 output logic [4:0] leading_zeroes
);

always_comb begin
    // Scan from MSB down to LSB to find the position of the first '1'
    if (result[27]) leading_zeroes = 5'd0; 
    else if (result[26]) leading_zeroes = 5'd1;
    else if (result[25]) leading_zeroes = 5'd2;
    else if (result[24]) leading_zeroes = 5'd3;
    else if (result[23]) leading_zeroes = 5'd4;
    else if (result[22]) leading_zeroes = 5'd5;
    else if (result[21]) leading_zeroes = 5'd6;
    else if (result[20]) leading_zeroes = 5'd7;
    else if (result[19]) leading_zeroes = 5'd8;
    else if (result[18]) leading_zeroes = 5'd9;
    else if (result[17]) leading_zeroes = 5'd10;
    else if (result[16]) leading_zeroes = 5'd11;
    else if (result[15]) leading_zeroes = 5'd12;
    else if (result[14]) leading_zeroes = 5'd13;
    else if (result[13]) leading_zeroes = 5'd14;
    else if (result[12]) leading_zeroes = 5'd15;
    else if (result[11]) leading_zeroes = 5'd16;
    else if (result[10]) leading_zeroes = 5'd17;
    else if (result[9])  leading_zeroes = 5'd18;
    else if (result[8])  leading_zeroes = 5'd19;
    else if (result[7])  leading_zeroes = 5'd20;
    else if (result[6])  leading_zeroes = 5'd21;
    else if (result[5])  leading_zeroes = 5'd22;
    else if (result[4])  leading_zeroes = 5'd23;
    else if (result[3])  leading_zeroes = 5'd24;
    else if (result[2])  leading_zeroes = 5'd25;
    else if (result[1])  leading_zeroes = 5'd26;
    else if (result[0])  leading_zeroes = 5'd27;
    // If no '1' is found the input is exactly zero (28 leading zeroes)
    else leading_zeroes = 5'd28; 
end

endmodule