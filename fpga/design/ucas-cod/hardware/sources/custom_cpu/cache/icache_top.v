`timescale 10ns / 1ns

`define CACHE_SET	8
`define CACHE_WAY	4
`define TAG_LEN		24
`define LINE_LEN	256

module icache_top(
    input clk,
    input rst,
    input from_cpu_inst_req_valid,
    input[31:0] from_cpu_inst_req_addr,
    output to_cpu_inst_req_ready,
    output to_cpu_cache_rsp_valid,
    output[31:0] to_cpu_cache_rsp_data,
    input from_cpu_cache_rsp_ready,
    output to_mem_rd_req_valid,
    output[31:0] to_mem_rd_req_addr,
    input from_mem_rd_req_ready,
    input from_mem_rd_rsp_valid,
    input[31:0] from_mem_rd_rsp_data,
    input from_mem_rd_rsp_last,
    output to_mem_rd_rsp_ready
);
	localparam INIT = 0, IDLE = 1, HIT = 2, REQUEST = 3, RECEIVE = 4, RESPONSE = 5;
	reg[2:0] current, next;
	always @(posedge clk) begin
		if (rst) begin
			current <= INIT;
		end
		else begin
			current <= next;
		end
	end

	reg[`TAG_LEN + $clog2(`CACHE_SET) - 1:0] address;
	always @(posedge clk) begin
		if (current == IDLE) begin
			address <= from_cpu_inst_req_addr[31:5];
		end
	end
	reg[`CACHE_WAY - 1:0] lru[0:`CACHE_SET - 1][0:`CACHE_WAY - 1];
	reg[$clog2(`CACHE_WAY) - 1:0] way;
	always @(posedge clk) begin
		case (current)
			HIT, RESPONSE: begin
				lru[address[2:0]][way] <= 4'b1111;
				lru[address[2:0]][0][way] <= 0;
				lru[address[2:0]][1][way] <= 0;
				lru[address[2:0]][2][way] <= 0;
				lru[address[2:0]][3][way] <= 0;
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
			HIT, RESPONSE: begin
				valid_array[address[2:0]][way] <= 1;
			end
		endcase
	end
	wire[`CACHE_WAY - 1:0] hit;
	wire[`CACHE_WAY - 1:0] valid = valid_array[from_cpu_inst_req_addr[7:5]];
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
			else if (!lru[from_cpu_inst_req_addr[7:5]][0]) begin
				way <= 0;
			end
			else if (!lru[from_cpu_inst_req_addr[7:5]][1]) begin
				way <= 1;
			end
			else if (!lru[from_cpu_inst_req_addr[7:5]][2]) begin
				way <= 2;
			end
			else begin
				way <= 3;
			end
		end
	end
	wire[`TAG_LEN - 1:0] tag[0:`CACHE_WAY - 1];
	assign hit[0] = valid[0] & (from_cpu_inst_req_addr[31:8] == tag[0]);
	assign hit[1] = valid[1] & (from_cpu_inst_req_addr[31:8] == tag[1]);
	assign hit[2] = valid[2] & (from_cpu_inst_req_addr[31:8] == tag[2]);
	assign hit[3] = valid[3] & (from_cpu_inst_req_addr[31:8] == tag[3]);
	always @(*) begin
		case (current)
			IDLE: begin
				if (from_cpu_inst_req_valid) begin
					if (hit) begin
						next = HIT;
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
					next = RESPONSE;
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
			default: begin
				next = IDLE;
			end
		endcase
	end

	reg[`LINE_LEN - 1:0] line_from_ram;
	wire[`CACHE_WAY - 1:0] write = (1 << way) & {4{current == RESPONSE}};
	wire[`LINE_LEN-1:0] line_from_cache[0:`CACHE_WAY - 1];
	data_array data0(clk, address[2:0], address[2:0], write[0], line_from_ram, line_from_cache[0]);
	tag_array tag0(clk, address[2:0], from_cpu_inst_req_addr[7:5], write[0], address[26:3], tag[0]);
	data_array data1(clk, address[2:0], address[2:0], write[1], line_from_ram, line_from_cache[1]);
	tag_array tag1(clk, address[2:0], from_cpu_inst_req_addr[7:5], write[1], address[26:3], tag[1]);
	data_array data2(clk, address[2:0], address[2:0], write[2], line_from_ram, line_from_cache[2]);
	tag_array tag2(clk, address[2:0], from_cpu_inst_req_addr[7:5], write[2], address[26:3], tag[2]);
	data_array data3(clk, address[2:0], address[2:0], write[3], line_from_ram, line_from_cache[3]);
	tag_array tag3(clk, address[2:0], from_cpu_inst_req_addr[7:5], write[3], address[26:3], tag[3]);

	reg[2:0] offset_to_cpu;
	always @(posedge clk) begin
		if (current == IDLE) begin
			offset_to_cpu <= from_cpu_inst_req_addr[4:2];
		end
	end
	reg[31:0] data;
	always @(posedge clk) begin
		case (current)
			HIT: begin
				data <= line_from_cache[way][offset_to_cpu * 32+:32];
			end
			RESPONSE: begin
				data <= line_from_ram[offset_to_cpu * 32+:32];
			end
			default: begin
				data <= 0;
			end
		endcase
	end
	assign to_cpu_cache_rsp_data = data;
	reg idle, response;
	always @(posedge clk) begin
		idle <= current == IDLE;
		response <= (current == HIT) | (current == RESPONSE);
	end
	assign to_cpu_cache_rsp_valid = response;
	assign to_cpu_inst_req_ready = idle;

	assign to_mem_rd_req_addr = address << 5;
	reg receive, request;
	always @(posedge clk) begin
		receive <= next == RECEIVE;
		request <= next == REQUEST;
	end
	assign to_mem_rd_rsp_ready = receive;
	assign to_mem_rd_req_valid = request;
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
	always @(posedge clk) begin
		if (from_mem_rd_rsp_valid & (current == RECEIVE)) begin
			line_from_ram[offset_from_ram * 32+:32] <= from_mem_rd_rsp_data;
		end
	end
endmodule
