`timescale 10 ns / 1 ns

`define DATA_WIDTH 32

module alu(input[`DATA_WIDTH - 1:0] A, input[`DATA_WIDTH - 1:0] B, input[2:0] ALUop, output Overflow, output CarryOut, output Zero, output[`DATA_WIDTH - 1:0] Result);
	wire[`DATA_WIDTH - 1:0] b = ALUop[2] ? ~B : B;
	wire[`DATA_WIDTH - 1:0] sum;
	assign {CarryOut, sum} = A + ALUop[2] + b ^ ALUop[2] << `DATA_WIDTH;

	assign Overflow = A[`DATA_WIDTH - 1] == b[`DATA_WIDTH - 1] && A[`DATA_WIDTH - 1] != sum[`DATA_WIDTH - 1];
	assign Result = ALUop == 3'b000 ? A & B :
					ALUop == 3'b001 ? A | B :
					ALUop == 3'b111 ? Overflow ^ sum[`DATA_WIDTH - 1] : sum;
	assign Zero = !Result;
endmodule
