`timescale 10ns / 1ns

`define CACHE_SET	8
`define CACHE_WAY	4
`define TAG_LEN		24
`define LINE_LEN	256

module dcache_top(
	input clk,
	input rst,
	input from_cpu_mem_req_valid,
	input from_cpu_mem_req,
	input[31:0] from_cpu_mem_req_addr,
	input[31:0] from_cpu_mem_req_wdata,
	input[3:0] from_cpu_mem_req_wstrb,
	output to_cpu_mem_req_ready,
	output to_cpu_cache_rsp_valid,
	output[31:0] to_cpu_cache_rsp_data,
	input from_cpu_cache_rsp_ready,
	output to_mem_rd_req_valid,
	output[31:0] to_mem_rd_req_addr,
	output[7:0] to_mem_rd_req_len,
	input from_mem_rd_req_ready,
	input from_mem_rd_rsp_valid,
	input[31:0] from_mem_rd_rsp_data,
	input from_mem_rd_rsp_last,
	output to_mem_rd_rsp_ready,
	output to_mem_wr_req_valid,
	output[31:0] to_mem_wr_req_addr,
	output[7:0] to_mem_wr_req_len,
	input from_mem_wr_req_ready,
	output to_mem_wr_data_valid,
	output[31:0] to_mem_wr_data,
	output[3:0] to_mem_wr_data_strb,
	output to_mem_wr_data_last,
	input from_mem_wr_data_ready
);
	localparam INIT = 0, IDLE = 1, HIT = 2, REQUEST = 3, RECEIVE = 4, RESPONSE = 5, TRANSMIT = 6, LAST = 7, WRITE = 8, BACK = 9;
	reg[3:0] current, next;
	always @(posedge clk) begin
		if (rst) begin
			current <= INIT;
		end
		else begin
			current <= next;
		end
	end

	reg wr;
	reg[`TAG_LEN + $clog2(`CACHE_SET) - 1:0] address_from_cpu;
	always @(posedge clk) begin
		if (current == IDLE) begin
			address_from_cpu <= from_cpu_mem_req_addr[31:5];
			wr <= from_cpu_mem_req;
		end
	end
	reg[`CACHE_WAY - 1:0] lru[0:`CACHE_SET - 1][0:`CACHE_WAY - 1];
	reg[$clog2(`CACHE_WAY) - 1:0] way;
	wire cache_current = address_from_cpu && !address_from_cpu[26:25];
	always @(posedge clk) begin
		case (current)
			INIT: begin
				lru[0][0] <= 0;
				lru[0][1] <= 0;
				lru[0][2] <= 0;
				lru[0][3] <= 0;
				lru[1][0] <= 0;
				lru[1][1] <= 0;
				lru[1][2] <= 0;
				lru[1][3] <= 0;
				lru[2][0] <= 0;
				lru[2][1] <= 0;
				lru[2][2] <= 0;
				lru[2][3] <= 0;
				lru[3][0] <= 0;
				lru[3][1] <= 0;
				lru[3][2] <= 0;
				lru[3][3] <= 0;
				lru[4][0] <= 0;
				lru[4][1] <= 0;
				lru[4][2] <= 0;
				lru[4][3] <= 0;
				lru[5][0] <= 0;
				lru[5][1] <= 0;
				lru[5][2] <= 0;
				lru[5][3] <= 0;
				lru[6][0] <= 0;
				lru[6][1] <= 0;
				lru[6][2] <= 0;
				lru[6][3] <= 0;
				lru[7][0] <= 0;
				lru[7][1] <= 0;
				lru[7][2] <= 0;
				lru[7][3] <= 0;
			end
			HIT, RESPONSE, WRITE: begin
				if (cache_current) begin
					lru[address_from_cpu[2:0]][way] <= 4'b1111;
					lru[address_from_cpu[2:0]][0][way] <= 0;
					lru[address_from_cpu[2:0]][1][way] <= 0;
					lru[address_from_cpu[2:0]][2][way] <= 0;
					lru[address_from_cpu[2:0]][3][way] <= 0;
				end
			end
		endcase
	end
	reg[`CACHE_WAY - 1:0] valid_array[0:`CACHE_SET - 1];
	always @(posedge clk) begin
		case (current)
			INIT: begin
				valid_array[0] <= 0;
				valid_array[1] <= 0;
				valid_array[2] <= 0;
				valid_array[3] <= 0;
				valid_array[4] <= 0;
				valid_array[5] <= 0;
				valid_array[6] <= 0;
				valid_array[7] <= 0;
			end
			HIT, RESPONSE, WRITE: begin
				if (cache_current) begin
					valid_array[address_from_cpu[2:0]][way] <= 1;
				end
			end
		endcase
	end
	wire[`CACHE_WAY - 1:0] valid = valid_array[from_cpu_mem_req_addr[7:5]];
	wire[$clog2(`CACHE_WAY) - 1:0] replace =
		!lru[from_cpu_mem_req_addr[7:5]][0] ? 0 :
		!lru[from_cpu_mem_req_addr[7:5]][1] ? 1 :
		!lru[from_cpu_mem_req_addr[7:5]][2] ? 2 : 3;
	wire[`CACHE_WAY - 1:0] hit;
	always @(posedge clk) begin
		if (current == IDLE) begin
			if (hit[0]) begin
				way <= 0;
			end
			else if (hit[1]) begin
				way <= 1;
			end
			else if (hit[2]) begin
				way <= 2;
			end
			else if (hit[3]) begin
				way <= 3;
			end
			else if (~valid[0]) begin
				way <= 0;
			end
			else if (~valid[1]) begin
				way <= 1;
			end
			else if (~valid[2]) begin
				way <= 2;
			end
			else if (~valid[3]) begin
				way <= 3;
			end
			else begin
				way <= replace;
			end
		end
	end
	wire[`TAG_LEN - 1:0] tag[0:`CACHE_WAY - 1];
	assign hit[0] = valid[0] & (from_cpu_mem_req_addr[31:8] == tag[0]);
	assign hit[1] = valid[1] & (from_cpu_mem_req_addr[31:8] == tag[1]);
	assign hit[2] = valid[2] & (from_cpu_mem_req_addr[31:8] == tag[2]);
	assign hit[3] = valid[3] & (from_cpu_mem_req_addr[31:8] == tag[3]);
	reg[`CACHE_WAY - 1:0] dirty_array[0:`CACHE_SET - 1];
	always @(posedge clk) begin
		if (cache_current) begin
			case (current)
				RESPONSE: begin
					dirty_array[address_from_cpu[2:0]][way] <= 0;
				end
				WRITE: begin
					dirty_array[address_from_cpu[2:0]][way] <= 1;
				end
			endcase
		end
	end
	wire cache_next = from_cpu_mem_req_addr[29:5] && !from_cpu_mem_req_addr[31:30];
	reg[2:0] offset_to_ram;
	always @(*) begin
		case (current)
			IDLE: begin
				if (from_cpu_mem_req_valid) begin
					if (hit) begin
						if (from_cpu_mem_req) begin
							next = WRITE;
						end
						else begin
							next = HIT;
						end
					end
					else if (cache_next) begin
						if (dirty_array[from_cpu_mem_req_addr[7:5]][replace] & (&valid)) begin
							next = TRANSMIT;
						end
						else begin
							next = REQUEST;
						end
					end
					else if (from_cpu_mem_req) begin
						next = TRANSMIT;
					end
					else begin
						next = REQUEST;
					end
				end
				else begin
					next = IDLE;
				end
			end
			HIT: begin
				if (from_cpu_cache_rsp_ready) begin
					next = IDLE;
				end
				else begin
					next = HIT;
				end
			end
			REQUEST: begin
				if (from_mem_rd_req_ready) begin
					next = RECEIVE;
				end
				else begin
					next = REQUEST;
				end
			end
			RECEIVE: begin
				if (from_mem_rd_rsp_valid & from_mem_rd_rsp_last) begin
					if (wr) begin
						next = WRITE;
					end
					else begin
						next = RESPONSE;
					end
				end
				else begin
					next = RECEIVE;
				end
			end
			RESPONSE: begin
				if (from_cpu_cache_rsp_ready) begin
					next = IDLE;
				end
				else begin
					next = RESPONSE;
				end
			end
			TRANSMIT: begin
				if (cache_current) begin
					if (from_mem_wr_data_ready & (offset_to_ram == 7)) begin
						next = LAST;
					end
					else begin
						next = TRANSMIT;
					end
				end
				else if (from_mem_wr_req_ready) begin
					next = LAST;
				end
				else begin
					next = TRANSMIT;
				end
			end
			LAST: begin
				if (from_mem_wr_data_ready) begin
					if (cache_current) begin
						next = REQUEST;
					end
					else begin
						next = WRITE;
					end
				end
				else begin
					next = LAST;
				end
			end
			WRITE: begin
				next = BACK;
			end
			default: begin
				next = IDLE;
			end
		endcase
	end

	reg receive;
	always @(posedge clk) begin
		receive <= current == RECEIVE;
	end
	reg[2:0] offset_from_ram;
	always @(posedge clk) begin
		case (current)
			RECEIVE: begin
				if (from_mem_rd_rsp_valid) begin
					offset_from_ram <= offset_from_ram + 1;
				end
			end
			default: begin
				offset_from_ram <= 0;
			end
		endcase
	end
	reg[2:0] offset_from_cpu;
	reg[3:0] strobe;
	reg[31:0] data_from_cpu;
	always @(posedge clk) begin
		if (current == IDLE) begin
			data_from_cpu <= from_cpu_mem_req_wdata;
			offset_from_cpu <= from_cpu_mem_req_addr[4:2];
			strobe <= from_cpu_mem_req_wstrb;
		end
	end
	reg[`LINE_LEN - 1:0] line_to_cache;
	wire[`LINE_LEN-1:0] line_from_cache[0:`CACHE_WAY - 1];
	wire[7:0] offset_to_cache = (offset_from_cpu & {3{cache_current}}) * 32;
	always @(posedge clk) begin
		case (current)
			RECEIVE, RESPONSE: begin
				if (from_mem_rd_rsp_valid) begin
					line_to_cache[offset_from_ram * 32+:32] <= from_mem_rd_rsp_data;
				end
			end
			WRITE, BACK: begin
				if (cache_current) begin
					if (~receive) begin
						line_to_cache <= line_from_cache[way];
					end
					case (strobe)
						4'b0001: begin
							line_to_cache[offset_to_cache+:8] <= data_from_cpu[7:0];
						end
						4'b0010: begin
							line_to_cache[offset_to_cache + 8+:8] <= data_from_cpu[15:8];
						end
						4'b0100: begin
							line_to_cache[offset_to_cache + 16+:8] <= data_from_cpu[23:16];
						end
						4'b1000: begin
							line_to_cache[offset_to_cache + 24+:8] <= data_from_cpu[31:24];
						end
						4'b0011: begin
							line_to_cache[offset_to_cache+:16] <= data_from_cpu[15:0];
						end
						4'b1100: begin
							line_to_cache[offset_to_cache + 16+:16] <= data_from_cpu[31:16];
						end
						default: begin
							line_to_cache[offset_to_cache+:32] <= data_from_cpu;
						end
					endcase
				end
			end
			default: begin
				line_to_cache <= 0;
			end
		endcase
	end
	wire[`CACHE_WAY - 1:0] write = (1 << way) & {4{cache_current & ((current == RESPONSE) | (current == BACK))}};
	data_array data_0(clk, address_from_cpu[2:0], (current == IDLE) ? from_cpu_mem_req_addr[7:5] : address_from_cpu[2:0], write[0], line_to_cache, line_from_cache[0]);
	tag_array tag_0(clk, address_from_cpu[2:0], from_cpu_mem_req_addr[7:5], write[0], address_from_cpu[26:3], tag[0]);
	data_array data_1(clk, address_from_cpu[2:0], (current == IDLE) ? from_cpu_mem_req_addr[7:5] : address_from_cpu[2:0], write[1], line_to_cache, line_from_cache[1]);
	tag_array tag_1(clk, address_from_cpu[2:0], from_cpu_mem_req_addr[7:5], write[1], address_from_cpu[26:3], tag[1]);
	data_array data_2(clk, address_from_cpu[2:0], (current == IDLE) ? from_cpu_mem_req_addr[7:5] : address_from_cpu[2:0], write[2], line_to_cache, line_from_cache[2]);
	tag_array tag_2(clk, address_from_cpu[2:0], from_cpu_mem_req_addr[7:5], write[2], address_from_cpu[26:3], tag[2]);
	data_array data_3(clk, address_from_cpu[2:0], (current == IDLE) ? from_cpu_mem_req_addr[7:5] : address_from_cpu[2:0], write[3], line_to_cache, line_from_cache[3]);
	tag_array tag_3(clk, address_from_cpu[2:0], from_cpu_mem_req_addr[7:5], write[3], address_from_cpu[26:3], tag[3]);

	reg[31:0] data_to_cpu;
	always @(posedge clk) begin
		case (current)
			HIT: begin
				data_to_cpu <= line_from_cache[way][offset_to_cache+:32];
			end
			RESPONSE: begin
				data_to_cpu <= line_to_cache[offset_to_cache+:32];
			end
			default: begin
				data_to_cpu <= 0;
			end
		endcase
	end
	assign to_cpu_cache_rsp_data = data_to_cpu;
	reg ready, response;
	always @(posedge clk) begin
		ready <= (next == HIT) | (next == WRITE) | (next == RESPONSE);
		response <= (current == HIT) | (current == RESPONSE);
	end
	assign to_cpu_cache_rsp_valid = response;
	assign to_cpu_mem_req_ready = ready;

	assign to_mem_rd_req_addr = address_from_cpu << 5;
	assign to_mem_wr_data_strb = 4'b1111;
	reg[31:0] address_from_cache;
	always @(posedge clk) begin
		if (current == IDLE) begin
			if (cache_next) begin
				address_from_cache <= {tag[replace], from_cpu_mem_req_addr[7:5], 5'd0};
			end
			else begin
				address_from_cache <= from_cpu_mem_req_addr;
			end
		end
	end
	assign to_mem_wr_req_addr = address_from_cache;
	reg last, receive_next, request, transmit, transmit0;
	always @(posedge clk) begin
		last <= ((next == TRANSMIT) & ~cache_next) | ((current == TRANSMIT) & ~cache_current) | (next == LAST);
		receive_next <= next == RECEIVE;
		request <= next == REQUEST;
		transmit <= (current == TRANSMIT) | (next == LAST);
		transmit0 <= (next == TRANSMIT) & (~(from_mem_wr_req_ready & transmit0)) & (!offset_to_ram);
	end
	assign to_mem_wr_data_last = last;
	assign to_mem_rd_rsp_ready = receive_next;
	assign to_mem_rd_req_valid = request;
	assign to_mem_wr_data_valid = transmit;
	assign to_mem_wr_req_valid = transmit0;
	reg[7:0] length;
	always @(posedge clk) begin
		if (current == IDLE) begin
			length <= cache_next * 7;
		end
	end
	assign to_mem_rd_req_len = length;
	assign to_mem_wr_req_len = length;
	always @(posedge clk) begin
		case (current)
			TRANSMIT: begin
				if (from_mem_wr_data_ready | from_mem_wr_req_ready) begin
					offset_to_ram <= offset_to_ram + 1;
				end
			end
			default: begin
				offset_to_ram <= 0;
			end
		endcase
	end
	reg[31:0] data_to_ram;
	always @(posedge clk) begin
		if (current == IDLE) begin
			if (cache_next) begin
				data_to_ram <= line_from_cache[replace][31:0];
			end
			else begin
				data_to_ram <= from_cpu_mem_req_wdata;
			end
		end
		else if ((from_mem_wr_data_ready | from_mem_wr_req_ready) & current == TRANSMIT) begin
			if (cache_current) begin
				data_to_ram <= line_from_cache[way][offset_to_ram * 32+:32];
			end
			else begin
				data_to_ram <= data_from_cpu;
			end
		end
	end
	assign to_mem_wr_data = data_to_ram;
endmodule
