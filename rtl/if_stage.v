module if_stage (
    input  wire        clk,
    input  wire        rst,
    input  wire        stall,
    input  wire        flush,
    input  wire [31:0] jalr_target,
    input  wire        is_compressed,   // from ID for current instr (optional, see below)

    input  wire        branch_taken,
    input  wire [31:0] pc_branch,
    input  wire [31:0] imm,
    input  wire        jump,
    input  wire        jump_r,
    input  wire [31:0] rs1value,
    input  wire [31:0] jump_target,

    input  wire [31:0] din,
    input  wire        we,

    output reg  [31:0] dout,        // 32-bit: {16'b0, half} for C; full word for 32-bit
    output reg  [31:0] next_addr,
    output reg  [31:0] curr_addr
);

    // Instruction memory
    reg [31:0] mem [0:1023];

    // Read helpers
    wire [31:0] word_at_curr = mem[curr_addr[11:2]];
    wire [15:0] half_at_curr = curr_addr[1] ? word_at_curr[31:16] : word_at_curr[15:0];

    // Predecode “is compressed” from the actually fetched halfword
    // In RV32C: instr16[1:0] != 2'b11 => compressed (16-bit)
    wire        compressed_at_curr = (half_at_curr[1:0] != 2'b11);

    // Next PC selection — EX decision wins
    wire redirect = branch_taken || jump || jump_r;

    always @(*) begin
        if (jump_r)            next_addr = jalr_target;
        else if (jump)         next_addr = jump_target;
        else if (branch_taken) next_addr = jump_target;
        else                   next_addr = curr_addr + (compressed_at_curr ? 32'd2 : 32'd4);
    end

    // PC register
    always @(posedge clk or posedge rst) begin
        if (rst)
            curr_addr <= 32'h0;
        else if (redirect)
            curr_addr <= next_addr;
        else if (!stall)
            curr_addr <= next_addr;
    end

    // Synchronous write port (init / load)
    always @(posedge clk) begin
        if (we)
            mem[curr_addr[11:2]] <= din;
    end

    // Fetch/format instruction for decode
    // If compressed: present zero-extended 16-bit to ID
    // If 32-bit: present full word (must be at PC[1]==0)
    wire [31:0] word_at_next = mem[next_addr[11:2]];
    wire [15:0] half_at_next = next_addr[1] ? word_at_next[31:16] : word_at_next[15:0];
    wire        compressed_at_next = (half_at_next[1:0] != 2'b11);

    always @(posedge clk) begin
        if (redirect) begin
            dout <= compressed_at_next ? {16'b0, half_at_next} : word_at_next;
        end else if (flush) begin
            dout <= 32'h00000013; // NOP
        end else if (!stall) begin
            dout <= compressed_at_curr ? {16'b0, half_at_curr} : word_at_curr;
        end
        // else: hold dout during stall
    end

    // Example init: two compressed in one word, then a normal
    initial begin
      mem[0] = 32'h00000093;
      mem[1] = 32'h00600113;
      mem[2] = 32'h00108093;
      mem[3] = 32'hfe209ee3;
      mem[4] = 32'h00000013;
    end

    // Debug
    always @(posedge clk) begin
        $strobe("IF: PC=%h, dout=%h, C=%0d", curr_addr, dout, compressed_at_curr);
        if (branch_taken || jump)
            $display("Redirect to %h due to %s (pc_branch=%h imm=%h)",
                     jump_target, jump ? "JAL" : "Branch", pc_branch, imm);
    end
endmodule