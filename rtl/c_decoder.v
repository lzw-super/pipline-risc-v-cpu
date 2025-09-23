module c_decoder (
    input  wire [15:0] c_instr,         // 16-bit compressed instruction
    output reg  [31:0] expanded_instr   // 32-bit equivalent
);

    // RISC-V opcode constants
    localparam OPCODE_OP_IMM  = 7'b0010011;
    localparam OPCODE_OP      = 7'b0110011;
    localparam OPCODE_LOAD    = 7'b0000011;
    localparam OPCODE_STORE   = 7'b0100011;
    localparam OPCODE_JAL     = 7'b1101111;
    localparam OPCODE_BRANCH  = 7'b1100011;
    localparam OPCODE_LUI     = 7'b0110111;
    localparam OPCODE_JALR = 7'b1100111;

    // Temporary registers (must be declared here in Verilog-2001)
    reg [4:0] rd;
    reg [4:0] rs2;
    reg [4:0] rs1;
    reg [11:0] imm;

    always @(*) begin
        // Default: NOP (ADDI x0, x0, 0)
        expanded_instr = 32'h00000013;
        rd  = 5'd0;
        rs2 = 5'd0;
        imm = 12'd0;

        case (c_instr[1:0])
            2'b00: begin
               case (c_instr[15:13])
                   3'b000: begin // C.ADDI4SPN
                       rd  = {2'b01, c_instr[4:2]};
                       imm = { c_instr[10:7], c_instr[12:11], c_instr[5], c_instr[6], 2'b00 };
                       expanded_instr = { imm, 5'd2, 3'b000, rd, OPCODE_OP_IMM };
                   end
                   3'b010: begin // C.LW
                       rd  = {2'b01, c_instr[4:2]};
                       rs1 = {2'b01, c_instr[9:7]};
                       imm = {5'b0, c_instr[5], c_instr[12:10], c_instr[6], 2'b00};
                       expanded_instr = { imm, rs1, 3'b010, rd, OPCODE_LOAD };
                   end
                   3'b110: begin // C.SW
                       rs2 = {2'b01, c_instr[4:2]};
                       rs1 = {2'b01, c_instr[9:7]};
                       imm = {5'b0, c_instr[5], c_instr[12], c_instr[11:10], c_instr[6], 2'b00};
                       expanded_instr = { imm[11:5], rs2, rs1, 3'b010, imm[4:0], OPCODE_STORE };
                   end
                   default: begin
                       expanded_instr = 32'h00000013; // NOP for unsupported patterns
                   end
               endcase
           end

            2'b01: begin
                case (c_instr[15:13])
                    3'b000: begin // C.ADDI
                        rd  = c_instr[11:7];
                        imm = { {6{c_instr[12]}}, c_instr[6:2] }; // sign-extend
                        expanded_instr = { imm, rd, 3'b000, rd, OPCODE_OP_IMM };
                    end
                    3'b001: begin // C.JAL (RV32 only)
                        imm = { {12{c_instr[12]}}, c_instr[8], c_instr[10:9], c_instr[6],
                                c_instr[7], c_instr[2], c_instr[11], c_instr[5:3], 1'b0 };
                        expanded_instr = { imm, 5'd1, OPCODE_JAL }; // rd = x1 (link reg)
                    end
                    3'b010: begin // C.LI
                        rd  = c_instr[11:7];
                        imm = { {6{c_instr[12]}}, c_instr[6:2] };
                        expanded_instr = { imm, 5'd0, 3'b000, rd, OPCODE_OP_IMM };
                    end
                    3'b011: begin // C.LUI / C.ADDI16SP
                        rd  = c_instr[11:7];
                        if (rd == 5'd2) begin // C.ADDI16SP
                            imm = { {3{c_instr[12]}}, c_instr[4:3], c_instr[5],
                                    c_instr[2], c_instr[6], 4'b0000 };
                            expanded_instr = { imm, 5'd2, 3'b000, 5'd2, OPCODE_OP_IMM };
                        end else begin // C.LUI
                            imm = { {14{c_instr[12]}}, c_instr[6:2], 12'b0 };
                            expanded_instr = { imm[31:12], rd, OPCODE_LUI };
                        end
                    end
                    3'b100: begin // C.SRLI / C.SRAI / C.ANDI
                        rs1 = {2'b01, c_instr[9:7]};
                        if (c_instr[11:10] == 2'b00) begin // SRLI
                            imm = {7'b0, c_instr[6:2]};
                            expanded_instr = { imm, rs1, 3'b101, rs1, OPCODE_OP_IMM };
                        end else if (c_instr[11:10] == 2'b01) begin // SRAI
                            imm = {7'b0100000, c_instr[6:2]};
                            expanded_instr = { imm, rs1, 3'b101, rs1, OPCODE_OP_IMM };
                        end else if (c_instr[11:10] == 2'b10) begin // ANDI
                            imm = { {6{c_instr[12]}}, c_instr[6:2] };
                            expanded_instr = { imm, rs1, 3'b111, rs1, OPCODE_OP_IMM };
                        end
                    end
                    3'b101: begin // C.J
                        imm = { {12{c_instr[12]}}, c_instr[8], c_instr[10:9], c_instr[6],
                                c_instr[7], c_instr[2], c_instr[11], c_instr[5:3], 1'b0 };
                        expanded_instr = { imm, 5'd0, OPCODE_JAL }; // rd = x0
                    end
                    3'b110: begin // C.BEQZ
                        rs1 = {2'b01, c_instr[9:7]};
                        imm = { {4{c_instr[12]}}, c_instr[6:5], c_instr[2],
                                c_instr[11:10], c_instr[4:3], 1'b0 };
                        expanded_instr = { imm[11:5], rs1, 5'd0, 3'b000, imm[4:0], OPCODE_BRANCH };
                    end
                    3'b111: begin // C.BNEZ
                        rs1 = {2'b01, c_instr[9:7]};
                        imm = { {4{c_instr[12]}}, c_instr[6:5], c_instr[2],
                                c_instr[11:10], c_instr[4:3], 1'b0 };
                        expanded_instr = { imm[11:5], rs1, 5'd0, 3'b001, imm[4:0], OPCODE_BRANCH };
                    end
                    default: begin
                        expanded_instr = 32'h00000013; // NOP
                    end
                endcase
            end

            2'b10: begin
                case (c_instr[15:13])
                    3'b000: begin // C.SLLI
                        rd  = c_instr[11:7];
                        imm = {7'b0, c_instr[6:2]};
                        expanded_instr = { imm, rd, 3'b001, rd, OPCODE_OP_IMM };
                    end
                    3'b010: begin // C.LWSP
                        rd  = c_instr[11:7];
                        imm = {4'b0, c_instr[3:2], c_instr[12], c_instr[6:4], 2'b00};
                        expanded_instr = { imm, 5'd2, 3'b010, rd, OPCODE_LOAD };
                    end
                    3'b100: begin
                        if (c_instr[12] == 1'b0 && c_instr[6:2] != 5'd0) begin
                            // C.MV
                            rd  = c_instr[11:7];
                            rs2 = c_instr[6:2];
                            expanded_instr = { 7'b0000000, rs2, rd, 3'b000, rd, OPCODE_OP };
                        end else if (c_instr[12] == 1'b1 && c_instr[6:2] != 5'd0) begin
                            // C.ADD
                            rd  = c_instr[11:7];
                            rs2 = c_instr[6:2];
                            expanded_instr = { 7'b0000000, rs2, rd, 3'b000, rd, OPCODE_OP };
                        end else if (c_instr[12] == 1'b0 && c_instr[6:2] == 5'd0) begin
                            // C.JR
                            rs1 = c_instr[11:7];
                            expanded_instr = { 12'b0, rs1, 3'b000, 5'd0, OPCODE_JALR };
                        end else if (c_instr[12] == 1'b1 && c_instr[6:2] == 5'd0) begin
                            // C.JALR
                            rs1 = c_instr[11:7];
                            expanded_instr = { 12'b0, rs1, 3'b000, 5'd1, OPCODE_JALR };
                        end
                    end
                    3'b110: begin // C.SWSP
                        rs2 = c_instr[6:2];
                        imm = {4'b0, c_instr[8:7], c_instr[12:9], 2'b00};
                        expanded_instr = { imm[11:5], rs2, 5'd2, 3'b010, imm[4:0], OPCODE_STORE };
                    end
                    default: begin
                        expanded_instr = 32'h00000013; // NOP
                    end
                endcase
            end
        endcase
    end

endmodule