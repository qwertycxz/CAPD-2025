`timescale 10 ns / 1 ns

`define DATA_WIDTH 32
`define ADDR_WIDTH 5

module reg_file(input clk, input[`ADDR_WIDTH - 1:0] waddr, input[`ADDR_WIDTH - 1:0] raddr1, input[`ADDR_WIDTH - 1:0] raddr2, input wen, input[`DATA_WIDTH - 1:0] wdata, output[`DATA_WIDTH - 1:0] rdata1, output[`DATA_WIDTH - 1:0] rdata2);
	reg[`DATA_WIDTH - 1:0] regs[1:(1 << `ADDR_WIDTH) - 1];
	assign rdata1 = raddr1 ? regs[raddr1] : 0;
	assign rdata2 = raddr2 ? regs[raddr2] : 0;

	always @(posedge clk) begin
		if (waddr && wen) begin
			regs[waddr] <= wdata;
		end
	end
endmodule
