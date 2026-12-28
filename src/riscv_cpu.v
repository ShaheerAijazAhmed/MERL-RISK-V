// Single-cycle RISC-V processor (RV32I subset)
// Instructions: R-type, I-type arithmetic, lw, sw, beq, lui, jal
`timescale 1ns / 1ns

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  ctrl,   // {funct7[5], funct3}
    output reg  [31:0] result,
    output wire        zero
);
    always @(*) begin
        case (ctrl)
            4'b0000: result = a + b;
            4'b1000: result = a - b;
            4'b0001: result = a << b[4:0];
            4'b0010: result = {31'b0, $signed(a) < $signed(b)};
            4'b0011: result = {31'b0, a < b};
            4'b0100: result = a ^ b;
            4'b0101: result = a >> b[4:0];
            4'b1101: result = $signed(a) >>> b[4:0];
            4'b0110: result = a | b;
            4'b0111: result = a & b;
            default: result = 32'b0;
        endcase
    end

    assign zero = (result == 32'b0);
endmodule

module register_file (
    input  wire        clk,
    input  wire        we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wd,
    output wire [31:0] rd1,
    output wire [31:0] rd2
);
    reg [31:0] regs [0:31];
    integer i;

    initial for (i = 0; i < 32; i = i + 1) regs[i] = 32'b0;

    always @(posedge clk)
        if (we && rd != 5'd0) regs[rd] <= wd;

    assign rd1 = regs[rs1];
    assign rd2 = regs[rs2];
endmodule

module imm_gen (
    input  wire [31:0] instr,
    input  wire [2:0]  sel,    // 0:I  1:S  2:B  3:U  4:J
    output reg  [31:0] imm
);
    always @(*) begin
        case (sel)
            3'd0: imm = {{20{instr[31]}}, instr[31:20]};
            3'd1: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            3'd2: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            3'd3: imm = {instr[31:12], 12'b0};
            3'd4: imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            default: imm = 32'b0;
        endcase
    end
endmodule

module control_unit (
    input  wire [6:0] opcode,
    output reg        reg_write,
    output reg        alu_src,     // 1: immediate
    output reg        mem_read,
    output reg        mem_write,
    output reg        branch,
    output reg        jump,
    output reg  [1:0] result_src,  // 0:ALU  1:memory  2:PC+4  3:immediate
    output reg  [1:0] alu_op,      // 0:add  1:sub  2:R-type  3:I-type
    output reg  [2:0] imm_sel
);
    always @(*) begin
        {reg_write, alu_src, mem_read, mem_write, branch, jump} = 6'b0;
        result_src = 2'd0;
        alu_op     = 2'd0;
        imm_sel    = 3'd0;
        case (opcode)
            7'h33: begin reg_write = 1; alu_op = 2'd2; end
            7'h13: begin reg_write = 1; alu_src = 1; alu_op = 2'd3; end
            7'h03: begin reg_write = 1; alu_src = 1; mem_read = 1; result_src = 2'd1; end
            7'h23: begin alu_src = 1; mem_write = 1; imm_sel = 3'd1; end
            7'h63: begin branch = 1; alu_op = 2'd1; imm_sel = 3'd2; end
            7'h37: begin reg_write = 1; result_src = 2'd3; imm_sel = 3'd3; end
            7'h6f: begin reg_write = 1; jump = 1; result_src = 2'd2; imm_sel = 3'd4; end
            default: ;
        endcase
    end
endmodule

module alu_control (
    input  wire [1:0] alu_op,
    input  wire [2:0] funct3,
    input  wire       funct7_5,
    output reg  [3:0] ctrl
);
    always @(*) begin
        case (alu_op)
            2'd0: ctrl = 4'b0000;
            2'd1: ctrl = 4'b1000;
            2'd2: ctrl = {funct7_5 & (funct3 == 3'd0 || funct3 == 3'd5), funct3};
            // I-type: bit 30 only selects srai; there is no subi
            default: ctrl = {funct7_5 & (funct3 == 3'd5), funct3};
        endcase
    end
endmodule

module riscv_cpu (
    input  wire        clk,
    input  wire        reset,
    output reg  [31:0] pc
);
    reg [31:0] imem [0:127];
    reg [31:0] dmem [0:255];

    wire [31:0] instr = imem[pc[8:2]];
    wire [31:0] imm, rd1, rd2, alu_result, pc_plus4;
    wire [3:0]  alu_ctrl;
    wire        zero, reg_write, alu_src, mem_read, mem_write, branch, jump;
    wire [1:0]  result_src, alu_op;
    wire [2:0]  imm_sel;
    reg  [31:0] write_data;

    control_unit cu (
        .opcode(instr[6:0]), .reg_write(reg_write), .alu_src(alu_src),
        .mem_read(mem_read), .mem_write(mem_write), .branch(branch), .jump(jump),
        .result_src(result_src), .alu_op(alu_op), .imm_sel(imm_sel)
    );

    register_file rf (
        .clk(clk), .we(reg_write & ~reset),
        .rs1(instr[19:15]), .rs2(instr[24:20]), .rd(instr[11:7]),
        .wd(write_data), .rd1(rd1), .rd2(rd2)
    );

    imm_gen ig (.instr(instr), .sel(imm_sel), .imm(imm));

    alu_control ac (
        .alu_op(alu_op), .funct3(instr[14:12]), .funct7_5(instr[30]), .ctrl(alu_ctrl)
    );

    alu main_alu (
        .a(rd1), .b(alu_src ? imm : rd2), .ctrl(alu_ctrl),
        .result(alu_result), .zero(zero)
    );

    assign pc_plus4 = pc + 32'd4;

    always @(*) begin
        case (result_src)
            2'd0: write_data = alu_result;
            2'd1: write_data = mem_read ? dmem[alu_result[9:2]] : 32'b0;
            2'd2: write_data = pc_plus4;
            default: write_data = imm;
        endcase
    end

    always @(posedge clk) begin
        if (reset) pc <= 32'b0;
        else       pc <= (jump | (branch & zero)) ? pc + imm : pc_plus4;

        if (mem_write & ~reset) dmem[alu_result[9:2]] <= rd2;
    end
endmodule
