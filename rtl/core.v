//============================================================================
// 文件名: core.v
// 功能描述: RISC-V RV32IMC 流水线 CPU 顶层模块
//
// 本模块实现了一个5级流水线处理器，包含：
//   - IF (Instruction Fetch): 取指阶段
//   - ID (Instruction Decode): 译码阶段
//   - EX (Execute): 执行阶段
//   - MEM (Memory Access): 内存访问阶段
//   - WB (Write Back): 写回阶段
//
// 主要功能:
//   1. 连接各个流水线阶段的子模块
//   2. 实现流水线寄存器，在各阶段之间传递数据
//   3. 处理数据冒险（转发和暂停）
//   4. 处理控制冒险（分支预测和流水线刷新）
//   5. 支持压缩指令(RV32C)的透明处理
//
// 作者: vlsienthusiast00x
// 适用对象: RISC-V CPU 初学者
//============================================================================

module core (
    input wire clk,        // 系统时钟信号，所有流水线操作同步于此时钟
    input wire rst         // 异步复位信号，高电平有效，用于初始化流水线
);


    //==========================================================================
    // 内部信号声明
    // 这些信号用于连接各个流水线阶段和子模块
    //==========================================================================

    //--- 取指阶段(IF)输出信号 ---
    wire [31:0] din;       // 从指令内存读取的指令数据    数据输入（用于初始化指令内存）
    wire [31:0] ram_out;   // 指令内存输出（可能包含压缩指令）    取出的指令（32位标准或16位压缩指令高位补零）

    //--- 分支和跳转相关信号 ---
    wire branch;           // ID阶段识别的分支指令标志    表示指令是否为分支指令 

    //--- 指令译码字段 ---
    wire [6:0] opcode;     // 操作码，决定指令类型（R/I/S/B/U/J型）
    wire [6:0] funct7;     // 功能码7位，用于区分同opcode的不同操作（如ADD/SUB）
    wire [4:0] rd;         // 目标寄存器编号（写入结果的寄存器）
    wire [4:0] rs1;        // 源寄存器1编号
    wire [4:0] rs2;        // 源寄存器2编号
    wire [2:0] funct3;     // 功能码3位，进一步指定操作类型
    wire [31:0] imm;       // 立即数，根据指令类型进行符号扩展

    //--- 控制信号（来自ID阶段的控制单元）---
    wire regwrite;         // 寄存器写使能，WB阶段写寄存器文件时有效    
    wire alusrc;           // ALU第二操作数来源选择：0=rs2值，1=立即数
    wire memread;          // 内存读使能，加载指令(LW)时有效
    wire memwrite;         // 内存写使能，存储指令(SW)时有效
    wire jump;             // JAL指令标志（无条件跳转并链接）
    wire jump_r;           // JALR指令标志（寄存器间接跳转）
    wire [1:0] aluop;      // ALU操作类型码，用于确定ALU控制信号
    wire memtoreg;         // 写回数据来源：0=ALU结果，1=内存数据
    wire [3:0] alu_control;// 最终的ALU控制信号，决定执行何种运算

    //--- 寄存器文件输出 ---
    wire [31:0] rs1value;  // rs1寄存器的值
    wire [31:0] rs2value;  // rs2寄存器的值

    //--- ALU输出 ---
    wire [31:0] alu_result;// ALU运算结果
    wire [31:0] mem_data;  // 从数据内存读取的数据（加载指令）
    wire zero;             // ALU零标志位，用于分支条件判断   变松还alu的计算结果是否为0

    //--- 调试信号 ---
    wire [31:0] x3_debug;  // 寄存器x3的值（调试用）
    wire [31:0] x5_debug;  // 寄存器x5的值（调试用）
    wire [31:0] x10_debug; // 寄存器x10的值（调试用，通常是返回值）
    wire [31:0] x7_debug;  // 寄存器x7的值（调试用）
    wire [31:0] x4_debug;  // 寄存器x4的值（调试用）
    wire [31:0] x2_debug;  // 寄存器x2的值（调试用，栈指针）

    //--- 分支相关信号 ---
    wire [2:0] branch_type;// 分支类型（来自funct3），决定比较方式 
    // 对于时序的值最好是分为当前值curr 以及下一个值next 
    wire [31:0] pc_next;   // 顺序执行的下一个PC值 
    wire [31:0] pc_curr;   // 当前PC值

    //--- 流水线控制信号 ---
    wire stall;            // 流水线暂停信号，加载-使用冒险时有效
    wire flush;            // 流水线刷新信号，控制冒险时清除流水线
    wire is_auipc;         // AUIPC指令标志（PC+立即数）
    wire is_lui;           // LUI指令标志（加载高位立即数）

    //--- 分支预测相关信号 ---
    wire btb_hit;          // BTB命中标志，表示找到了缓存的分支目标
    wire [31:0] predicted_target; // BTB预测的分支目标地址
    wire predict_taken;    // BHT预测的跳转标志

    //--- 前置声明（用于解决forward reference问题）---
    reg branch_taken_EX;   // 分支实际跳转标志
    reg jump_EX;           // JAL指令标志
    reg jump_r_EX;         // JALR指令标志
    wire [31:0] alu_A;     // ALU操作数A
    wire [31:0] alu_B_pre; // ALU操作数B预处理值
    wire [1:0] forwardA;   // 转发控制A
    wire [1:0] forwardB;   // 转发控制B
    reg [31:0] alu_result_MEM; // MEM阶段ALU结果
    wire [31:0] write_data_core; // 写回数据
    reg [31:0] imm_EX;     // EX阶段立即数
    reg [31:0] pc_ID_EX;   // EX阶段PC值


    //==========================================================================
    // IF/ID 流水线寄存器    指令和pc值    
    // 功能: 将取指阶段(IF)的结果传递到译码阶段(ID)
    //==========================================================================

    reg [31:0] instr_ID;   // ID阶段的指令（32位，可能是扩展后的压缩指令）

    reg [31:0] pc_ID;      // ID阶段的PC值（用于计算跳转目标地址）

    // NOP指令定义：ADDI x0, x0, 0（不产生任何效果的空指令）
    // 用于流水线暂停和刷新时插入气泡
    localparam [31:0] NOP = 32'h0000_0013;

    reg [31:0] pc_fetch;   // 用于延迟PC值，确保与指令同步传递到ID阶段


    //==========================================================================
    // 压缩指令处理
    // RV32C扩展支持16位压缩指令，提高代码密度
    //==========================================================================

    // 检测当前指令是否为压缩指令
    // RISC-V规范：16位指令的最低2位不等于11
    //   - 00, 01, 10: 表示16位压缩指令
    //   - 11: 表示32位标准指令
    wire is_compressed = (ram_out[1:0] != 2'b11);

    // 压缩指令扩展后的32位等效指令
    wire [31:0] expanded_instr;

    // 压缩指令解码器实例
    // 将16位压缩指令转换为等效的32位指令，对后续阶段透明
    c_decoder cdec (
        .c_instr(ram_out[15:0]),     // 输入：16位压缩指令
        .expanded_instr(expanded_instr) // 输出：32位等效指令
    );


    //==========================================================================
    // 取指阶段PC管理
    // PC需要在每个时钟周期更新，除非流水线暂停
    //==========================================================================

    always @(posedge clk or posedge rst) begin
        if (rst)
            pc_fetch <= 32'd0;        // 复位时PC清零
        else if (!stall)
            pc_fetch <= pc_curr;      // 正常情况下，保存当前PC用于传递到ID
    end


    //==========================================================================
    // IF/ID流水线寄存器更新逻辑
    //==========================================================================

    always @(posedge clk or posedge rst) begin
        if (rst || flush) begin
            // 复位或刷新时，插入NOP指令，清除流水线
            instr_ID <= NOP;
            pc_ID    <= 32'd0;
        end else if (!stall) begin
            // 正常情况下：
            // - 如果是压缩指令，使用扩展后的32位指令
            // - 如果是标准指令，直接使用原始32位指令
            instr_ID <= is_compressed ? expanded_instr : ram_out;
            pc_ID    <= pc_fetch;     // PC延迟一个周期，与指令同步
        end
        // 如果stall=1，保持当前值不变（暂停流水线）
    end


    //==========================================================================
    // ID/EX 流水线寄存器信号声明
    // 功能: 将译码阶段(ID)的结果传递到执行阶段(EX)
    //==========================================================================

    //--- 下一周期的ALU控制信号（在EX阶段使用）---
    wire[3:0]  alu_control_EX_next;

    //--- ID/EX流水线寄存器 ---
    reg [4:0]  rd_EX;          // 目标寄存器编号
    reg        memtoreg_EX;    // 写回数据来源选择
    reg [31:0] rs1_val_EX;     // rs1寄存器值
    reg [31:0] rs2_val_EX;     // rs2寄存器值
    reg        regwrite_EX;    // 寄存器写使能
    reg        alusrc_EX;      // ALU第二操作数来源
    reg        memread_EX;     // 内存读使能
    reg        memwrite_EX;    // 内存写使能
    reg [2:0]  funct3_EX;      // 功能码
    reg [6:0]  funct7_EX;      // 功能码7位
    reg [4:0] rs1_idx_EX;      // rs1寄存器编号（用于转发判断）
    reg [4:0] rs2_idx_EX;      // rs2寄存器编号（用于转发判断）
    // pc_ID_EX, imm_EX, jump_EX, jump_r_EX 已在前置声明中定义
    reg [2:0] branch_type_EX;  // 分支类型
    reg        branch_EX;      // 分支指令标志
    reg [1:0]  aluop_EX;       // ALU操作类型
    reg is_auipc_EX;           // AUIPC指令标志
    reg is_lui_EX;             // LUI指令标志
    reg jump_taken_EX;         // 跳转已执行标志
    reg [31:0] jump_target_EX; // 跳转目标地址
    wire [31:0] jalr_target_EX;// JALR的目标地址
    reg jal_or_jalr_EX;        // JAL或JALR标志


    //==========================================================================
    // JALR目标地址计算
    // JALR的跳转目标是 (rs1 + imm) & ~1，即清除最低位保证对齐
    //==========================================================================

    assign jalr_target_EX = (alu_A + imm_EX) & ~32'd1;


    //==========================================================================
    // 跳转目标地址计算
    // 对于JAL和条件分支，跳转目标是 PC + 立即数
    //==========================================================================

    always @* begin
      if (jump_EX || branch_taken_EX)
        jump_target_EX = pc_ID_EX + imm_EX;  // 跳转目标 = PC + 偏移量
      else
        jump_target_EX = 32'd0;              // 无跳转时目标为0
    end


    //==========================================================================
    // ALU操作数选择（带转发）
    // 这是数据冒险处理的关键部分
    //==========================================================================

    // ALU第一个操作数A的选择逻辑：
    // 1. AUIPC指令：使用PC值（实现PC+立即数）
    // 2. LUI指令：使用0（立即数直接作为结果）
    // 3. 转发优先级：
    //    - forwardA=10: 从EX/MEM阶段转发（最新结果）
    //    - forwardA=01: 从MEM/WB阶段转发
    //    - forwardA=00: 使用ID阶段读取的寄存器值
    assign alu_A =
        is_auipc_EX ? pc_ID_EX :
        is_lui_EX   ? 32'd0 :
        (forwardA == 2'b10) ? alu_result_MEM :      // 转发来自EX/MEM
        (forwardA == 2'b01) ? write_data_core :     // 转发来自MEM/WB
                              rs1_val_EX;           // 正常情况       类似双选 （pc或者是数据转发的rs1的值）

    // ALU第二个操作数B的预处理（用于分支比较）
    // 分支指令需要比较两个寄存器的原始值，不考虑立即数
    assign alu_B_pre =
        (forwardB == 2'b10) ? alu_result_MEM :
        (forwardB == 2'b01) ? write_data_core :
                              rs2_val_EX;

    // ALU第二个操作数B的最终选择：   也是双选  立即数或者是rs2的值  
    // 1. AUIPC/LUI：使用立即数
    // 2. alusrc=1：使用立即数（I型、S型、U型指令）
    // 3. 否则使用转发后的寄存器值 
    wire [31:0] alu_B =
        (is_auipc_EX || is_lui_EX) ? imm_EX :
        alusrc_EX ? imm_EX : alu_B_pre;


    //==========================================================================
    // ID/EX流水线寄存器更新逻辑
    //==========================================================================

    always @(posedge clk or posedge rst) begin
      if (rst || flush) begin
        // 复位或刷新：清除所有寄存器，插入气泡
        // 这确保错误的指令不会继续执行
        rd_EX          <= 5'd0;
        memtoreg_EX    <= 1'b0;
        rs1_val_EX     <= 32'd0;
        rs2_val_EX     <= 32'd0;
        regwrite_EX    <= 1'b0;
        alusrc_EX      <= 1'b0;
        memread_EX     <= 1'b0;
        memwrite_EX    <= 1'b0;
        funct3_EX      <= 3'd0;
        funct7_EX      <= 7'd0;
        aluop_EX       <= 2'b0;
        imm_EX         <= 32'd0;
        rs1_idx_EX     <= 5'd0;
        rs2_idx_EX     <= 5'd0;
        pc_ID_EX       <= 32'd0;
        branch_EX      <= 1'b0;
        branch_type_EX <= 3'd0;
        jump_EX        <= 1'b0;
        jump_r_EX      <= 1'b0;
        is_auipc_EX    <= 1'b0;
        is_lui_EX      <= 1'b0;

      end else if (stall) begin
        // 暂停时插入气泡（NOP指令）
        // 保持IF/ID不变，但ID/EX清除，避免冲突
        rd_EX          <= 5'd0;
        memtoreg_EX    <= 1'b0;
        rs1_val_EX     <= 32'd0;
        rs2_val_EX     <= 32'd0;
        regwrite_EX    <= 1'b0;
        alusrc_EX      <= 1'b0;
        memread_EX     <= 1'b0;
        memwrite_EX    <= 1'b0;
        funct3_EX      <= 3'd0;
        funct7_EX      <= 7'd0;
        aluop_EX       <= 2'b0;
        imm_EX         <= 32'd0;
        rs1_idx_EX     <= 5'd0;
        rs2_idx_EX     <= 5'd0;
        pc_ID_EX       <= 32'd0;
        branch_EX      <= 1'b0;
        branch_type_EX <= 3'd0;
        jump_EX        <= 1'b0;
        jump_r_EX      <= 1'b0;
        is_auipc_EX    <= 1'b0;
        is_lui_EX      <= 1'b0;

      end else begin
        // 正常情况：传递ID阶段的所有信息到EX阶段
        aluop_EX       <= aluop;
        rd_EX          <= rd;
        memtoreg_EX    <= memtoreg;
        rs1_val_EX     <= rs1value;
        rs2_val_EX     <= rs2value;
        regwrite_EX    <= regwrite;
        alusrc_EX      <= alusrc;
        memread_EX     <= memread;
        memwrite_EX    <= memwrite;
        funct3_EX      <= funct3;
        funct7_EX      <= funct7;
        imm_EX         <= imm;
        rs1_idx_EX     <= rs1;
        rs2_idx_EX     <= rs2;
        pc_ID_EX       <= pc_ID;
        branch_EX      <= branch;
        branch_type_EX <= branch_type;
        jump_EX        <= jump;
        jump_r_EX      <= jump_r;
        is_auipc_EX    <= is_auipc;
        is_lui_EX      <= is_lui;
      end
    end


    //==========================================================================
    // 分支条件判断逻辑
    // 在EX阶段根据branch_type判断分支是否应该跳转
    //==========================================================================

    // branch_taken_EX 已在前置声明中定义
    always @* begin
      branch_taken_EX = 1'b0;  // 默认不跳转

      if (branch_EX) begin
        // 根据funct3确定比较方式
        // 注意：比较使用转发后的操作数alu_A和alu_B_pre
        case (branch_type_EX)
          3'b000: branch_taken_EX = (alu_A == alu_B_pre);                      // BEQ: 相等跳转
          3'b001: branch_taken_EX = (alu_A != alu_B_pre);                      // BNE: 不相等跳转
          3'b100: branch_taken_EX = ($signed(alu_A) <  $signed(alu_B_pre));    // BLT: 有符号小于跳转
          3'b101: branch_taken_EX = ($signed(alu_A) >= $signed(alu_B_pre));    // BGE: 有符号大于等于跳转
          3'b110: branch_taken_EX = (alu_A <  alu_B_pre);                      // BLTU: 无符号小于跳转
          3'b111: branch_taken_EX = (alu_A >= alu_B_pre);                      // BGEU: 无符号大于等于跳转
          default: branch_taken_EX = 1'b0;
        endcase
      end
    end

    //==========================================================================
    // 流水线刷新信号赋值
    // 刷新条件：分支实际跳转、JAL跳转、或JALR跳转时需要刷新
    // 刷新会清除IF/ID和ID/EX寄存器，避免错误指令继续执行
    //==========================================================================
    assign flush = branch_taken_EX || jump_EX || jump_r_EX;


    //==========================================================================
    // EX/MEM 流水线寄存器
    // 功能: 将执行阶段(EX)的结果传递到内存访问阶段(MEM)
    //==========================================================================

    reg [31:0] alu_result_EX;   // EX阶段的ALU输出（下一周期变为alu_result_MEM）
    reg [4:0]  rd_MEM;          // 目标寄存器编号
    reg        memtoreg_MEM;    // 写回数据来源选择
    reg        memread_MEM;     // 内存读使能
    reg        memwrite_MEM;    // 内存写使能
    reg        regwrite_MEM;    // 寄存器写使能
    // alu_result_MEM 已在前置声明中定义


    //==========================================================================
    // EX/MEM流水线寄存器更新逻辑
    //==========================================================================

    always @(posedge clk or posedge rst) begin
      if (rst) begin
        // 复位时清除所有值
        alu_result_EX <= 32'd0;
        rd_MEM        <= 5'd0;
        memtoreg_MEM  <= 1'b0;
        memread_MEM   <= 1'b0;
        memwrite_MEM  <= 1'b0;
        regwrite_MEM  <= 1'b0;
        alu_result_MEM <= 32'd0;

      end else begin
        // 正常传递EX阶段的结果到MEM阶段
        alu_result_EX <= alu_result;     // ALU结果传递
        rd_MEM        <= rd_EX;          // 目标寄存器传递
        memtoreg_MEM  <= memtoreg_EX;    // 控制信号传递
        memread_MEM   <= memread_EX;
        memwrite_MEM  <= memwrite_EX;
        regwrite_MEM  <= regwrite_EX;
        alu_result_MEM <= alu_result;    // 同时保存用于转发
      end
    end


    //==========================================================================
    // MEM/WB 流水线寄存器
    // 功能: 将内存访问阶段(MEM)的结果传递到写回阶段(WB)
    //==========================================================================

    reg [4:0]  rd_WB;           // 目标寄存器编号
    reg        memtoreg_WB;     // 写回数据来源选择
    reg [31:0] mem_data_WB;     // 从内存读取的数据
    reg [31:0] alu_result_WB;   // ALU结果
    reg        is_csr_WB;       // CSR指令标志（当前未使用）
    reg        regwrite_WB;     // 寄存器写使能


    //==========================================================================
    // MEM/WB流水线寄存器更新逻辑
    //==========================================================================

    always @(posedge clk or posedge rst) begin
      if (rst) begin
        // 复位时清除
        rd_WB         <= 5'd0;
        memtoreg_WB   <= 1'b0;
        mem_data_WB   <= 32'd0;
        alu_result_WB <= 32'd0;
        is_csr_WB     <= 1'b0;
        regwrite_WB   <= 1'b0;
      end else begin
        // 传递MEM阶段的结果到WB阶段
        rd_WB         <= rd_MEM;
        memtoreg_WB   <= memtoreg_MEM;
        mem_data_WB   <= mem_data;        // 内存读取的数据
        alu_result_WB <= alu_result_MEM;  // ALU结果
        regwrite_WB   <= regwrite_MEM;
      end
    end


    //==========================================================================
    // 存储指令的数据传递
    // 存储指令(SW)需要在MEM阶段将数据写入内存
    //==========================================================================

    // 存储数据的转发选择
    // 存储指令的rs2值可能需要转发
    wire [31:0] rs2_for_store_EX =
        (forwardB == 2'b10) ? alu_result_MEM :  // 转发来自EX/MEM
        (forwardB == 2'b01) ? write_data_core : // 转发来自MEM/WB
                              rs2_val_EX;       // 正常情况

    reg [31:0] rs2_val_MEM;  // MEM阶段要存储的数据

    always @(posedge clk or posedge rst) begin
      if (rst) begin
        rs2_val_MEM <= 32'd0;
      end else begin
        rs2_val_MEM <= rs2_for_store_EX;  // 转发后的数据传递到MEM
      end
    end


    //==========================================================================
    // 写回阶段(WB)逻辑
    //==========================================================================

    // 寄存器写使能的最终判断
    // 必须满足两个条件：regwrite_WB=1 且 rd_WB≠0（x0寄存器不可写）
    wire reg_write = regwrite_WB && (rd_WB != 5'd0);

    // 写回数据的最终选择
    // memtoreg_WB=1时使用内存数据（加载指令）
    // memtoreg_WB=0时使用ALU结果（大多数指令）
    assign write_data_core = (memtoreg_WB ? mem_data_WB : alu_result_WB);



    //==========================================================================
    // 模块实例化
    // 连接各个子模块，构成完整的流水线CPU
    //==========================================================================

    //--- 转发单元 ---
    // 功能: 检测数据冒险，生成转发控制信号
    // 输入: EX阶段的源寄存器编号，MEM和WB阶段的目标寄存器编号和写使能
    // 输出: forwardA和forwardB，控制ALU操作数的来源
    // forwardA, forwardB 已在前置声明中定义

    forwarding_unit fwd (
      .EX_rs1(rs1_idx_EX),        // EX阶段的rs1编号
      .EX_rs2(rs2_idx_EX),        // EX阶段的rs2编号
      .MEM_rd(rd_MEM),            // MEM阶段的目标寄存器
      .MEM_regwrite(regwrite_MEM),// MEM阶段的寄存器写使能
      .WB_rd(rd_WB),              // WB阶段的目标寄存器
      .WB_regwrite(reg_write),    // WB阶段的寄存器写使能
      .forwardA(forwardA),        // rs1转发控制
      .forwardB(forwardB)         // rs2转发控制
    );


    //--- 冒险检测单元 ---
    // 功能: 检测加载-使用冒险，生成暂停信号
    // 当EX阶段有加载指令(LW)，且目标寄存器与ID阶段的源寄存器冲突时暂停
    hazard_detection_unit hdu (
        .ID_rs1(rs1),             // ID阶段的rs1编号
        .ID_rs2(rs2),             // ID阶段的rs2编号
        .EX_rd(rd_EX),            // EX阶段的目标寄存器
        .EX_memRead(memread_EX),  // EX阶段的内存读使能（加载指令标志）
        .stall(stall)             // 暂停信号输出
    );


    //==========================================================================
    // 分支预测逻辑
    // 预测下一个PC，减少分支延迟
    //==========================================================================

    // 预测的PC值选择
    // 如果BHT预测跳转且BTB命中，使用预测的目标地址
    // 否则使用顺序执行的下一个PC
    wire [31:0] predicted_pc = (predict_taken && btb_hit) ? predicted_target : pc_next;


    //--- 取指阶段模块 ---
    // 功能: 从指令内存取指令，管理PC更新
    if_stage pc_if_imem (
        .clk(clk),
        .rst(rst),
        .stall(stall),            // 暂停时PC不更新
        .flush(flush),            // 刷新时清除
        .jalr_target(jalr_target_EX),  // JALR的目标地址
        .branch_taken(branch_taken_EX), // 分支实际跳转标志
        .pc_branch(pc_ID_EX),     // 分支指令的PC
        .imm(imm_EX),             // 立即数（跳转偏移）
        .jump(jump_EX),           // JAL指令标志
        .jump_r(jump_r_EX),       // JALR指令标志
        .rs1value(rs1_val_EX),    // JALR计算目标的基址寄存器值
        .jump_target(jump_target_EX), // JAL/分支的目标地址
        .din(din),                // 数据输入（用于初始化内存）
        .we(1'b0),                // 写使能（仿真时不用）
        .dout(ram_out),           // 指令输出
        .next_addr(predicted_pc), // 下一个PC（预测或顺序）
        .curr_addr(pc_curr)       // 当前PC输出
    );


    //--- 译码阶段模块 ---
    // 功能: 译码指令，读取寄存器，生成控制信号
    id_stage id_stage_inst (
        .clk(clk),
        .instr(instr_ID),         // 待译码的指令
        .reg_write(reg_write),    // 寄存器写使能（来自WB）
        .rd_wb(rd_WB),            // 目标寄存器（来自WB）
        .wd(write_data_core),     // 写回数据（来自WB）

        // 译码输出：指令字段
        .opcode(opcode),
        .funct7(funct7),
        .rd(rd),
        .rs1(rs1),
        .rs2(rs2),
        .funct3(funct3),
        .imm(imm),

        // 控制信号输出
        .RegWrite(regwrite),
        .ALUSrc(alusrc),
        .MemRead(memread),
        .MemWrite(memwrite),
        .Branch(branch),
        .Jump(jump),
        .Jump_r(jump_r),
        .memtoreg(memtoreg),
        .ALUOp(aluop),
        .branch_type(branch_type),
        .AUIPC(is_auipc),
        .LUI(is_lui),

        // 寄存器值输出
        .rs1_val(rs1value),
        .rs2_val(rs2value)
    );


    //--- ALU/执行阶段模块 ---
    // 功能: 执行算术逻辑运算，生成ALU控制信号
    ex_stage alu_inst (
        .ALUOp(aluop_EX),         // ALU操作类型
        .funct3(funct3_EX),       // 功能码
        .funct7(funct7_EX),       // 功能码7位
        .ALUControl(alu_control), // ALU控制信号输出
        .A(alu_A),                // 操作数A（带转发）
        .B(alu_B),                // 操作数B（带转发）
        .pc_ID_EX(pc_ID_EX),      // PC值（用于跳转链接）
        .jump(jump_EX),
        .jump_r(jump_r_EX),
        .Result(alu_result),      // 运算结果
        .zero(zero)               // 零标志位
    );


    //--- 数据内存模块 ---
    // 功能: 执行加载/存储操作
    // 地址由ALU结果提供（对于加载/存储指令，ALU计算内存地址）
    data_ram data_ram_inst (
        .clk(clk),
        .we(memwrite_MEM),        // 写使能（存储指令）
        .addr(alu_result_MEM),    // 内存地址
        .din(rs2_val_MEM),        // 要存储的数据
        .dout(mem_data)           // 读取的数据（加载指令）
    );


    //--- 分支目标缓冲(BTB) ---
    // 功能: 缓存分支指令的目标地址，加速分支预测
    btb btb_inst (
        .clk(clk),
        .reset(rst),
        .fetch_pc(pc_curr),       // 取指时的PC（用于查找）
        .btb_hit(btb_hit),        // 输出 是否命中缓存 
        .predicted_target(predicted_target), // 输出 预测的目标地址
        .update_enable(branch_EX),// 更新使能（是否为分支指令（id阶段得到））
        .branch_pc(pc_ID_EX),     // 执行阶段的PC（上一指令的pc）
        .actual_target(jump_target_EX), // 实际目标地址（用于更新）
        .branch_taken(branch_taken_EX)   // 实际是否跳转 （计算分支指令是否发生跳转）
    );

    //--- 分支历史表(BHT) ---
    // 功能: 使用2位饱和计数器预测分支行为
    branch_predictor bp_inst (
        .clk(clk),
        .reset(rst),
        .fetch_pc(pc_curr),       // 取指时的PC（用于查找）
        .predict_taken(predict_taken), // 预测是否跳转
        .update_enable(branch_EX),// 更新使能（是否为分支指令（id阶段得到））
        .branch_pc(pc_ID_EX),     // 执行阶段的PC（上一指令的pc）
        .branch_taken(branch_taken_EX) // 实际是否跳转 （计算分支指令是否发生跳转）
    );


    //==========================================================================
    // 调试输出
    // 在每个时钟周期打印流水线状态，便于理解和调试
    //==========================================================================

    // 周期计数器
    reg [31:0] cycle = 0;
    always @(posedge clk) begin
        cycle <= cycle + 1;
    end

    // 流水线状态打印
    always @(posedge clk) begin
      if (!rst) begin
        // 打印当前周期号
        $display("=== Cycle %0d ===", cycle);

        // IF阶段状态
        $display("IF: PC=%h, instr=%h, is_compressed=%h", pc_curr, ram_out, is_compressed);

        // ID阶段状态
        $display("ID: instr_ID=%h, pc_ID=%h, imm=%h", instr_ID, pc_ID, imm);

        // EX阶段状态（分支和跳转相关）
        $display("EX: pc_ID_EX=%h, imm_EX=%h, branch=%b, jump=%b, jump_r=%b", pc_ID_EX, imm_EX, branch_EX, jump_EX, jump_r_EX);
        $display("    branch_type=%b, branch_taken=%b", branch_type_EX, branch_taken_EX);
        $display("    alu_A=%h, alu_B_pre=%h, alu_result=%h", alu_A, alu_B_pre, alu_result);

        // MEM阶段状态
        $display("MEM: alu_result_MEM=%h, mem_data=%h, rs2_val_MEM=%h", alu_result_MEM, mem_data, rs2_val_MEM);

        // WB阶段状态
        $display("WB: rd_WB=%0d, write_data_core=%h, regwrite_WB=%b", rd_WB, write_data_core, regwrite_WB);

        // 冒险处理状态
        $display("Forwarding: A=%b, B=%b | Stall=%b | Flush=%b", forwardA, forwardB, stall, flush);
        $display("");

        // JALR跳转的特殊提示
        if (jump_r)
        $display("JALR redirect to %h (rs1=%h imm=%h)",
            jalr_target_EX, alu_A, imm_EX);
      end
    end



endmodule