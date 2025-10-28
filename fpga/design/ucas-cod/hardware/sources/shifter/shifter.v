`timescale 10 ns / 1 ns

`define DATA_WIDTH 32

module shifter (input[`DATA_WIDTH - 1:0] A, input[4:0] B, input[1:0] Shiftop, output[`DATA_WIDTH - 1:0] Result);
	wire signed[`DATA_WIDTH - 1:0] a = A;
	assign Result =
		Shiftop == 2'b00 ? a << B :
		Shiftop == 2'b10 ? a >> B : a >>> B;
endmodule
