`timescale 10ns / 1ns

module simple_cpu(input clk, input rst, output[31:0] PC, input[31:0] Instruction, output[31:0] Address, output MemWrite, output[31:0] Write_data, output[3:0] Write_strb, input[31:0] Read_data, output MemRead);
	reg[31:0] pc_current;
	assign PC = pc_current;
	wire zero;
	wire signed[12:0] imm_b = {Instruction[31], Instruction[7], Instruction[30:25], Instruction[11:8], 1'b0};
	wire signed[20:0] imm_j = {Instruction[31], Instruction[19:12], Instruction[20], Instruction[30:21], 1'b0};
	wire signed[31:0] imm_u = Instruction[31:12] << 12;
	wire[31:0] offset =
		Instruction[6:0] == 7'b0010111 ? imm_u :
		Instruction[6:0] == 7'b1100011 ? imm_b : imm_j;
	wire[31:0] pc_jump = PC + offset;
	wire[31:0] pc_next = PC + 4;
	wire[31:0] result;
	always @(posedge clk) begin
		if (rst) begin
			pc_current <= 0;
		end
		else begin
			case (Instruction[6:0])
				7'b1100011: begin
					case(Instruction[14:12])
						3'b000: begin
							if (zero) begin
								pc_current <= pc_jump;
							end
							else begin
								pc_current <= pc_next;
							end
						end
						3'b001: begin
							if (zero) begin
								pc_current <= pc_next;
							end
							else begin
								pc_current <= pc_jump;
							end
						end
						3'b100, 3'b110: begin
							if (result[0]) begin
								pc_current <= pc_jump;
							end
							else begin
								pc_current <= pc_next;
							end
						end
						3'b101, 3'b111: begin
							if (result[0]) begin
								pc_current <= pc_next;
							end
							else begin
								pc_current <= pc_jump;
							end
						end
						default: begin
							pc_current <= pc_next;
						end
					endcase
				end
				7'b1100111: begin
					pc_current <= result[31:1] << 1;
				end
				7'b1101111: begin
					pc_current <= pc_jump;
				end
				default: begin
					pc_current <= pc_next;
				end
			endcase
		end
	end

	wire[7:0] byte_unsigned =
		result[1:0] == 2'b00 ? Read_data[7:0] :
		result[1:0] == 2'b01 ? Read_data[15:8] :
		result[1:0] == 2'b10 ? Read_data[23:16] : Read_data[31:24];
	wire[31:0] byte_unsigned_extended = byte_unsigned;
	wire[15:0] half_unsigned = result[1] == 1'b0 ? Read_data[15:0] : Read_data[31:16];
	wire[31:0] half_unsigned_extended = half_unsigned;
	wire signed[7:0] byte_signed = byte_unsigned;
	wire [31:0] byte_signed_extended = byte_signed;
	wire signed[15:0] half_signed = half_unsigned;
	wire [31:0] half_signed_extended = half_signed;
	wire[4:0] RF_waddr = Instruction[11:7];
	wire[31:0] shifted;
	wire[31:0] RF_wdata =
		Instruction[6:0] == 7'b0010111 ? pc_jump :
		Instruction[6:0] == 7'b0110111 ? imm_u :
		(Instruction[6:0] == 7'b1100111) | (Instruction[6:0] == 7'b1101111) ? pc_next :
		MemRead ? (
			Instruction[14:12] == 3'b000 ? byte_signed_extended :
			Instruction[14:12] == 3'b001 ? half_signed_extended :
			Instruction[14:12] == 3'b100 ? byte_unsigned_extended :
			Instruction[14:12] == 3'b101 ? half_unsigned_extended : Read_data
		) :
		(Instruction[4:0] == 5'b10011) & (Instruction[13:12] == 2'b01) ? shifted : result;
	wire RF_wen = Instruction[5:0] != 6'b100011;
	wire signed[31:0] rs1;
	wire signed[31:0] rs2;
	reg_file register(clk, RF_waddr, Instruction[19:15], Instruction[24:20], RF_wen, RF_wdata, rs1, rs2);

	wire signed[11:0] imm_i = Instruction[31:20];
	wire signed[11:0] imm_s = {Instruction[31:25], Instruction[11:7]};
	wire carry, overflow;
	alu alu_execute(rs1,
		(Instruction[6:0] == 7'b0000011) | (Instruction[6:0] == 7'b0010011) | (Instruction[6:0] == 7'b1100111) ? imm_i :
		Instruction[6:0] == 7'b0100011 ? imm_s : rs2,
		(Instruction[6:0] == 7'b0000011) | (Instruction[6:0] == 7'b0100011) ? 3'b010 :
		Instruction[6:0] == 7'b0110011 ? (
			Instruction[14:12] == 3'b000 ? (Instruction[30] ? 3'b110 : 3'b010) :
			Instruction[14:12] == 3'b010 ? 3'b111 :
			Instruction[14:12] == 3'b110 ? 3'b001 :
			Instruction[14:12] == 3'b111 ? 3'b000 : Instruction[14:12]
		) :
		Instruction[6:0] == 7'b1100011 ? (
			Instruction[14:13] == 2'b00 ? 3'b110 :
			Instruction[14:13] == 2'b10 ? 3'b111 : 3'b011
		) :
		Instruction[14:12] == 3'b000 ? 3'b010 :
		Instruction[14:12] == 3'b010 ? 3'b111 :
		Instruction[14:12] == 3'b110 ? 3'b001 :
		Instruction[14:12] == 3'b111 ? 3'b000 : Instruction[14:12],
	overflow, carry, zero, result);
	shifter shifter0(rs1, Instruction[5] ? rs2 : Instruction[24:20], {Instruction[14], Instruction[30]}, shifted);

	assign Address = result[31:2] << 2;
	assign MemRead = Instruction[6:0] == 7'b0000011;
	assign MemWrite = Instruction[6:0] == 7'b0100011;
	assign Write_data = rs2 << (
		Instruction[14:12] == 3'b000 ? result[1:0] << 3 :
		Instruction[14:12] == 3'b001 ? result[1] << 4 : 0
	);
	assign Write_strb =
		Instruction[14:12] == 3'b000 ? 4'b0001 << result[1:0] :
		Instruction[14:12] == 3'b001 ? 4'b0011 << (result[1] << 1) : 4'b1111;
endmodule
