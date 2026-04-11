//============================================================================
// 文件名: forwarding_unit.v
// 功能描述: 数据转发单元（Data Forwarding Unit）
//
// 数据转发是解决数据冒险的关键机制。
// 当一条指令需要读取前一条指令的结果时，如果结果尚未写回寄存器文件，
// 通过转发直接从流水线寄存器获取数据，避免不必要的暂停。
//
// 转发来源：
//   - 10: 从EX/MEM阶段转发（alu_result_MEM）- 最新的结果
//   - 01: 从MEM/WB阶段转发（write_data_core）- 较早的结果
//   - 00: 正常情况，使用ID阶段读取的寄存器值
//
// 转发优先级：EX/MEM > MEM/WB（因为EX/MEM的结果更新）
//
// 作者: vlsienthusiast00x
// 适用对象: RISC-V CPU 初学者
//============================================================================

module forwarding_unit (
    //--- 输入：EX阶段的源寄存器编号 ---
    input  wire [4:0] EX_rs1,        // EX阶段指令的rs1编号
    input  wire [4:0] EX_rs2,        // EX阶段指令的rs2编号

    //--- 输入：MEM阶段的目标寄存器和写使能 ---
    input  wire [4:0] MEM_rd,        // MEM阶段指令的目标寄存器编号
    input  wire       MEM_regwrite,  // MEM阶段是否要写寄存器

    //--- 输入：WB阶段的目标寄存器和写使能 ---
    input  wire [4:0] WB_rd,         // WB阶段指令的目标寄存器编号
    input  wire       WB_regwrite,   // WB阶段是否要写寄存器

    //--- 输出：转发控制信号 ---
    output reg  [1:0] forwardA,      // rs1的转发控制
    output reg  [1:0] forwardB       // rs2的转发控制
);

    //==========================================================================
    // 转发编码说明：
    //   forwardA/B = 00: 正常情况，使用rs_val_EX（ID阶段读取的值）
    //   forwardA/B = 10: 从EX/MEM转发（alu_result_MEM）
    //   forwardA/B = 01: 从MEM/WB转发（write_data_core）
    //==========================================================================

    always @(*) begin
        // 默认值：不转发，使用正常的寄存器值
        forwardA = 2'b00;
        forwardB = 2'b00;

        //======================================================================
        // forwardA判断：rs1是否需要转发？
        //======================================================================

        // 优先检查EX/MEM转发（最新数据）
        // 条件：MEM阶段要写寄存器，且目标寄存器不是x0，且目标寄存器等于EX阶段的rs1
        // 为什么排除x0？因为x0总是0，写x0是无意义的
        if (MEM_regwrite && (MEM_rd != 0) && (MEM_rd == EX_rs1))
            forwardA = 2'b10;  // 从EX/MEM转发

        // 其次检查MEM/WB转发（较旧数据）
        // 条件：WB阶段要写寄存器，且目标寄存器不是x0，且目标寄存器等于EX阶段的rs1
        // 注意：如果MEM阶段也匹配，EX/MEM优先级更高（上面的if已处理）
        else if (WB_regwrite && (WB_rd != 0) && (WB_rd == EX_rs1))
            forwardA = 2'b01;  // 从MEM/WB转发

        //======================================================================
        // forwardB判断：rs2是否需要转发？
        // 与forwardA逻辑完全相同，只是检查的是rs2
        //======================================================================

        if (MEM_regwrite && (MEM_rd != 0) && (MEM_rd == EX_rs2))
            forwardB = 2'b10;  // 从EX/MEM转发
        else if (WB_regwrite && (WB_rd != 0) && (WB_rd == EX_rs2))
            forwardB = 2'b01;  // 从MEM/WB转发
    end    // 存在先后所以用if-else语句 
endmodule