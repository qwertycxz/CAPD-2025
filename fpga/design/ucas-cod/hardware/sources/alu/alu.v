`timescale 10 ns / 1 ns

`define DATA_WIDTH 32

module alu(input[`DATA_WIDTH - 1:0] A, input[`DATA_WIDTH - 1:0] B, input[2:0] ALUop, output Overflow, output CarryOut, output Zero, output[`DATA_WIDTH - 1:0] Result);
	wire substract = ALUop[0] | ALUop[2];
	wire[`DATA_WIDTH - 1:0] b = substract ? ~B : B;

	wire[`DATA_WIDTH - 1:0] sum;
	assign {CarryOut, sum} = A + substract + b ^ substract << `DATA_WIDTH;

	assign Overflow = A[`DATA_WIDTH - 1] == b[`DATA_WIDTH - 1] && A[`DATA_WIDTH - 1] != sum[`DATA_WIDTH - 1];
	wire[`DATA_WIDTH - 1:0] or_out = A | B;

	assign Result =
		ALUop == 3'b000 ? A & B :
		ALUop == 3'b001 ? or_out :
		ALUop == 3'b011 ? CarryOut :
		ALUop == 3'b100 ? A ^ B :
		ALUop == 3'b101 ? ~or_out :
		ALUop == 3'b111 ? Overflow ^ sum[`DATA_WIDTH - 1] : sum;
	assign Zero = !Result;
endmodule
