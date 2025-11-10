`timescale 10ns / 1ns

module custom_cpu(
	input clk,
	input rst,
	output[31:0] PC,
	output Inst_Req_Valid,
	input Inst_Req_Ready,
	input[31:0] Instruction,
	input Inst_Valid,
	output Inst_Ready,
	output[31:0] Address,
	output MemWrite,
	output[31:0] Write_data,
	output[3:0] Write_strb,
	output MemRead,
	input Mem_Req_Ready,
	input[31:0] Read_data,
	input Read_data_Valid,
	output Read_data_Ready,
	input intr,
	output[31:0] cpu_perf_cnt_0,
	output[31:0] cpu_perf_cnt_1,
	output[31:0] cpu_perf_cnt_2,
	output[31:0] cpu_perf_cnt_3,
	output[31:0] cpu_perf_cnt_4,
	output[31:0] cpu_perf_cnt_5,
	output[31:0] cpu_perf_cnt_6,
	output[31:0] cpu_perf_cnt_7,
	output[31:0] cpu_perf_cnt_8,
	output[31:0] cpu_perf_cnt_9,
	output[31:0] cpu_perf_cnt_10,
	output[31:0] cpu_perf_cnt_11,
	output[31:0] cpu_perf_cnt_12,
	output[31:0] cpu_perf_cnt_13,
	output[31:0] cpu_perf_cnt_14,
	output[31:0] cpu_perf_cnt_15,
	output[69:0] inst_retire
);
	localparam INIT = 0, IF = 1, IW = 2, ID = 3, EX = 4, LD = 5, RDW = 6, WB = 7, ST = 8;
	reg[3:0] current, next;
	always @(posedge clk) begin
		if (rst) begin
			current <= INIT;
		end
		else begin
			current <= next;
		end
	end

	reg[3:0] execute_next;
	always @(posedge clk) begin
		if (next == ID) begin
			case (Instruction[6:0])
				7'b0000011: begin
					execute_next <= LD;
				end
				7'b0100011: begin
					execute_next <= ST;
				end
				7'b1100011: begin
					execute_next <= IF;
				end
				default: begin
					execute_next <= WB;
				end
			endcase
		end
	end
	always @(*) begin
		case (current)
			IF: begin
				if (Inst_Req_Ready) begin
					next = IW;
				end
				else begin
					next = IF;
				end
			end
			IW: begin
				if (Inst_Valid) begin
					next = ID;
				end
				else begin
					next = IW;
				end
			end
			ID: begin
				next = EX;
			end
			EX: begin
				next = execute_next;
			end
			LD: begin
				if (Mem_Req_Ready) begin
					next = RDW;
				end
				else begin
					next = LD;
				end
			end
			RDW: begin
				if (Read_data_Valid) begin
					next = WB;
				end
				else begin
					next = RDW;
				end
			end
			ST: begin
				if (Mem_Req_Ready) begin
					next = IF;
				end
				else begin
					next = ST;
				end
			end
			default: begin
				next = IF;
			end
		endcase
	end

	reg instruction_ready, instruction_request;
	always @(posedge clk) begin
		instruction_ready <= rst | (next == IW);
		instruction_request <= ~rst & (next == IF);
	end
	assign Inst_Ready = instruction_ready;
	assign Inst_Req_Valid = instruction_request;
	reg[31:0] pc_jump;
	wire[31:0] alu_out;
	always @(posedge clk) begin
		if (rst) begin
			pc_jump <= 0;
		end
		else if (next == EX) begin
			pc_jump <= alu_out;
		end
	end
	reg[31:0] pc_next;
	always @(posedge clk) begin
		if (rst) begin
			pc_next <= 0;
		end
		else if (next == IW) begin
			pc_next <= alu_out;
		end
	end
	localparam RESULT = 0, NEVER = 1, EQUAL = 2, NOT_EQUAL = 3, LESS_THAN = 4, GREATER_EQUAL = 5, ALWAYS = 6;
	reg[2:0] branch;
	always @(posedge clk) begin
		if (rst) begin
			branch <= NEVER;
		end
		else if (next == ID) begin
			case (Instruction[6:0])
				7'b1100011: begin
					case (Instruction[14:12])
						3'b000: begin
							branch <= EQUAL;
						end
						3'b001: begin
							branch <= NOT_EQUAL;
						end
						3'b100, 3'b110: begin
							branch <= LESS_THAN;
						end
						default: begin
							branch <= GREATER_EQUAL;
						end
					endcase
				end
				7'b1100111: begin
					branch <= RESULT;
				end
				7'b1101111: begin
					branch <= ALWAYS;
				end
				default: begin
					branch <= NEVER;
				end
			endcase
		end
	end
	reg[31:0] pc_current;
	wire zero;
	always @(posedge clk) begin
		if (rst) begin
			pc_current <= 0;
		end
		else if (current == EX) begin
			case (branch)
				NEVER: begin
					pc_current <= pc_next;
				end
				EQUAL: begin
					if (zero) begin
						pc_current <= pc_jump;
					end
					else begin
						pc_current <= pc_next;
					end
				end
				NOT_EQUAL: begin
					if (zero) begin
						pc_current <= pc_next;
					end
					else begin
						pc_current <= pc_jump;
					end
				end
				LESS_THAN: begin
					if (alu_out[0]) begin
						pc_current <= pc_jump;
					end
					else begin
						pc_current <= pc_next;
					end
				end
				GREATER_EQUAL: begin
					if (alu_out[0]) begin
						pc_current <= pc_next;
					end
					else begin
						pc_current <= pc_jump;
					end
				end
				ALWAYS: begin
					pc_current <= pc_jump;
				end
				default: begin
					pc_current <= alu_out[31:1] << 1;
				end
			endcase
		end
	end
	assign PC = pc_current;

	reg[4:0] rd_address, rs1_address, rs2_address;
	reg[31:0] imm_u;
	always @(posedge clk) begin
		if (next == ID) begin
			imm_u <= Instruction[31:12] << 12;
			rd_address <= Instruction[11:7];
			rs1_address <= Instruction[19:15];
			rs2_address <= Instruction[24:20];
		end
	end
	wire[4:0] RF_waddr = rd_address;
	localparam NOTHING = 0, SIGNED_BYTE = 1, SIGNED_HALF = 2, WORD = 3, UNSIGNED_BYTE = 4, UNSIGNED_HALF = 5, ALU = 6, SHIFTER = 7, JUMP = 8, NEXT = 9, UPPER = 10;
	reg[3:0] write_register;
	always @(posedge clk) begin
		if (next == ID) begin
			case (Instruction[6:0])
				7'b0000011: begin
					case (Instruction[14:12])
						3'b000: begin
							write_register <= SIGNED_BYTE;
						end
						3'b001: begin
							write_register <= SIGNED_HALF;
						end
						3'b100: begin
							write_register <= UNSIGNED_BYTE;
						end
						3'b101: begin
							write_register <= UNSIGNED_HALF;
						end
						default: begin
							write_register <= WORD;
						end
					endcase
				end
				7'b0010011, 7'b0110011: begin
					case (Instruction[13:12])
						2'b01: begin
							write_register <= SHIFTER;
						end
						default: begin
							write_register <= ALU;
						end
					endcase
				end
				7'b0010111: begin
					write_register <= JUMP;
				end
				7'b0110111: begin
					write_register <= UPPER;
				end
				7'b1100111, 7'b1101111: begin
					write_register <= NEXT;
				end
				default: begin
					write_register <= NOTHING;
				end
			endcase
		end
	end
	wire RF_wen = write_register && current == WB;
	reg[31:0] rd_data;
	wire[7:0] byte_unsigned =
		alu_out[1:0] == 2'b00 ? Read_data[7:0] :
		alu_out[1:0] == 2'b01 ? Read_data[15:8] :
		alu_out[1:0] == 2'b10 ? Read_data[23:16] : Read_data[31:24];
	wire[15:0] half_unsigned = alu_out[1] ? Read_data[31:16] : Read_data[15:0];
	wire[31:0] shifter_out;
	wire signed[7:0] byte_signed = byte_unsigned;
	wire signed[15:0] half_signed = half_unsigned;
	always @(posedge clk) begin
		if (next == WB) begin
			case (write_register)
				SIGNED_BYTE: begin
					rd_data <= byte_signed;
				end
				SIGNED_HALF: begin
					rd_data <= half_signed;
				end
				WORD: begin
					rd_data <= Read_data;
				end
				UNSIGNED_BYTE: begin
					rd_data <= byte_unsigned;
				end
				UNSIGNED_HALF: begin
					rd_data <= half_unsigned;
				end
				ALU: begin
					rd_data <= alu_out;
				end
				SHIFTER: begin
					rd_data <= shifter_out;
				end
				JUMP: begin
					rd_data <= pc_jump;
				end
				NEXT: begin
					rd_data <= pc_next;
				end
				default: begin
					rd_data <= imm_u;
				end
			endcase
		end
	end
	wire[31:0] rs1_data, rs2_data;
	reg_file register(clk, rd_address, rs1_address, rs2_address, RF_wen, rd_data, rs1_data, rs2_data);
	wire[31:0] RF_wdata = rd_data;

	reg[2:0] execute_operation;
	always @(posedge clk) begin
		if (next == ID) begin
			case (Instruction[6:0])
				7'b0000011, 7'b0100011: begin
					execute_operation <= 3'b010;
				end
				7'b0110011: begin
					case (Instruction[14:12])
						3'b000: begin
							if (Instruction[30]) begin
								execute_operation <= 3'b110;
							end
							else begin
								execute_operation <= 3'b010;
							end
						end
						3'b010: begin
							execute_operation <= 3'b111;
						end
						3'b110: begin
							execute_operation <= 3'b001;
						end
						3'b111: begin
							execute_operation <= 3'b000;
						end
						default: begin
							execute_operation <= Instruction[14:12];
						end
					endcase
				end
				7'b1100011: begin
					case (Instruction[14:13])
						2'b00: begin
							execute_operation <= 3'b110;
						end
						2'b10: begin
							execute_operation <= 3'b111;
						end
						default: begin
							execute_operation <= 3'b011;
						end
					endcase
				end
				default: begin
					case (Instruction[14:12])
						3'b000: begin
							execute_operation <= 3'b010;
						end
						3'b010: begin
							execute_operation <= 3'b111;
						end
						3'b110: begin
							execute_operation <= 3'b001;
						end
						3'b111: begin
							execute_operation <= 3'b000;
						end
						default: begin
							execute_operation <= Instruction[14:12];
						end
					endcase
				end
			endcase
		end
	end
	wire[31:0] in1 = (current == IW) | (current == ID) ? pc_current : rs1_data;
	reg signed[11:0] imm_i;
	reg signed[11:0] imm_s;
	always @(posedge clk) begin
		if (next == ID) begin
			imm_i <= Instruction[31:20];
			imm_s <= {Instruction[31:25], Instruction[11:7]};
		end
	end
	localparam REGISTER = 0, IMMEDIATE = 1, STORE = 2;
	reg[1:0] execute_in2;
	always @(posedge clk) begin
		if (next == ID) begin
			case (Instruction[6:0])
				7'b0000011, 7'b0010011, 7'b1100111: begin
					execute_in2 <= IMMEDIATE;
				end
				7'b0100011: begin
					execute_in2 <= STORE;
				end
				default: begin
					execute_in2 <= REGISTER;
				end
			endcase
		end
	end
	reg[31:0] alu_in2;
	wire signed[12:0] imm_b = {Instruction[31], Instruction[7], Instruction[30:25], Instruction[11:8], 1'b0};
	wire signed[20:0] imm_j = {Instruction[31], Instruction[19:12], Instruction[20], Instruction[30:21], 1'b0};
	always @(posedge clk) begin
		case (next)
			IF: begin
				alu_in2 <= 4;
			end
			ID: begin
				case (Instruction[6:0])
					7'b0010111: begin
						alu_in2 <= Instruction[31:12] << 12;
					end
					7'b1100011: begin
						alu_in2 <= imm_b;
					end
					default: begin
						alu_in2 <= imm_j;
					end
				endcase
			end
			EX: begin
				case (execute_in2)
					IMMEDIATE: begin
						alu_in2 <= imm_i;
					end
					STORE: begin
						alu_in2 <= imm_s;
					end
					default: begin
						alu_in2 <= rs2_data;
					end
				endcase
			end
			default: begin
				alu_in2 <= alu_in2;
			end
		endcase
	end
	wire carry, overflow;
	alu alu_unique(in1, alu_in2, (current == IW) | (current == ID) ? 3'b010 : execute_operation, overflow, carry, zero, alu_out);
	reg shifter_register;
	reg[1:0] shifter_operation;
	reg[4:0] shamt;
	always @(posedge clk) begin
		if (next == ID) begin
			shamt <= Instruction[24:20];
			shifter_operation <= {Instruction[14], Instruction[30]};
			shifter_register <= Instruction[5];
		end
	end
	shifter shifter_unique(in1, shifter_register ? rs2_data : shamt, shifter_operation, shifter_out);

	reg ram_read, ram_write, ram_ready;
	reg[31:0] ram_address;
	always @(posedge clk) begin
		ram_address <= alu_out[31:2] << 2;
		ram_read <= next == LD;
		ram_write <= next == ST;
		ram_ready <= rst | (next == RDW);
	end
	assign Address = ram_address;
	assign MemRead = ram_read;
	assign MemWrite = ram_write;
	assign Read_data_Ready = ram_ready;
	reg[1:0] write_ram;
	always @(posedge clk) begin
		if (next == ID) begin
			case (Instruction[14:12])
				3'b000: begin
					write_ram <= SIGNED_BYTE;
				end
				3'b001: begin
					write_ram <= SIGNED_HALF;
				end
				default: begin
					write_ram <= WORD;
				end
			endcase
		end
	end
	reg[3:0] ram_strobe;
	reg[31:0] ram_data;
	always @(posedge clk) begin
		if (next == ST) begin
			case (write_ram)
				SIGNED_BYTE: begin
					ram_data <= rs2_data << {alu_out[1:0], 3'd0};
					ram_strobe <= 4'b0001 << alu_out[1:0];
				end
				SIGNED_HALF: begin
					ram_data <= rs2_data << {alu_out[1], 4'd0};
					ram_strobe <= 4'b0011 << {alu_out[1], 1'd0};
				end
				default: begin
					ram_data <= rs2_data;
					ram_strobe <= 4'b1111;
				end
			endcase
		end
	end
	assign Write_data = ram_data;
	assign Write_strb = ram_strobe;

	reg[31:0] pc_retire;
	always @(posedge clk) begin
		if (current == IF) begin
			pc_retire <= pc_current;
		end
	end
	assign inst_retire = {RF_wen, rd_address, rd_data, pc_retire};

	reg[31:0] cycle;
	always @(posedge clk) begin
		if (rst) begin
			cycle <= 0;
		end
		else begin
			cycle <= cycle + 1;
		end
	end
	assign cpu_perf_cnt_0 = cycle;
endmodule
