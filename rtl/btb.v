//============================================================================
// 文件名: btb.v
// 功能描述: 分支目标缓冲（Branch Target Buffer, BTB）
//
// BTB缓存分支指令的目标地址，加速分支预测。
// 与BHT配合使用：
//   - BHT：预测是否跳转
//   - BTB：预测跳转到哪里
//
// BTB结构：
//   - 每个条目包含：有效位、标签、目标地址
//   - 索引：使用PC的中间位
//   - 标签：用于区分不同的分支指令
//
// 工作流程：
//   1. 取指时查询BTB，如果命中且BHT预测跳转，使用缓存的地址
//   2. 分支实际执行时更新BTB（记录分支目标）
//
// 作者: vlsienthusiast00x
// 适用对象: RISC-V CPU 初学者
//============================================================================

module btb (
    //--- 系统信号 ---
    input clk,                        // 系统时钟
    input reset,                      // 异步复位信号

    //--- 取指阶段接口（查找） ---
    input [31:0] fetch_pc,            // 当前取指的PC地址
    output reg btb_hit,               // BTB是否命中
    output reg [31:0] predicted_target, // 预测的分支目标地址

    //--- 分支判决接口（更新） ---
    // 当分支实际跳转时，更新BTB
    input update_enable,              // 更新使能（遇到分支指令）
    input [31:0] branch_pc,           // 分支指令的PC地址
    input [31:0] actual_target,       // 分支实际的目标地址
    input branch_taken                // 分支是否实际跳转
);

    //==========================================================================
    // 参数配置
    //==========================================================================

    parameter BTB_ENTRIES = 256;      // BTB表大小：256条目  支持256条指令 
    parameter BTB_INDEX_BITS = 8;     // 索引位数：log2(256) = 8
    parameter TAG_BITS = 12;          // 标签位数：用于区分不同分支  新引入 

    //==========================================================================
    // BTB存储结构
    // 每个条目包含：
    //   - valid：有效位，表示条目是否有效
    //   - tag：标签，用于识别不同的分支指令
    //   - target：目标地址，分支跳转的目标
    //==========================================================================

    reg valid [0:BTB_ENTRIES-1];                  // 有效位数组
    reg [TAG_BITS-1:0] tag_array [0:BTB_ENTRIES-1];  // 标签数组
    reg [31:0] target_array [0:BTB_ENTRIES-1];    // 目标地址数组

    //==========================================================================
    // 索引和标签计算
    //==========================================================================

    wire [BTB_INDEX_BITS-1:0] fetch_index;   // 取指时的BTB索引
    wire [TAG_BITS-1:0] fetch_tag;           // 取指时的标签
    wire [BTB_INDEX_BITS-1:0] update_index;  // 更新时的BTB索引
    wire [TAG_BITS-1:0] update_tag;          // 更新时的标签

    // 取指索引：PC[9:2]（跳过低2位字节对齐）
    assign fetch_index  = fetch_pc[BTB_INDEX_BITS+1:2];

    // 取指标签：PC的高位（用于区分同索引的不同分支）
    assign fetch_tag    = fetch_pc[BTB_INDEX_BITS+TAG_BITS+1:BTB_INDEX_BITS+2];

    // 更新索引和标签（类似取指）
    assign update_index = branch_pc[BTB_INDEX_BITS+1:2];
    assign update_tag   = branch_pc[BTB_INDEX_BITS+TAG_BITS+1:BTB_INDEX_BITS+2];

    //==========================================================================
    // BTB查找逻辑（组合逻辑）
    // 取指时查询BTB，检查是否有缓存的分支目标
    //==========================================================================

    always @(*) begin
        // 命中条件：条目有效且标签匹配  valid[fetch_index]表示指令会跳转  tag_array[fetch_index] == fetch_tag 表示是存储的那个跳转指令 
        if (valid[fetch_index] && tag_array[fetch_index] == fetch_tag) begin
            btb_hit = 1'b1;                           // BTB命中
            predicted_target = target_array[fetch_index]; // 返回缓存的目标地址
        end else begin
            btb_hit = 1'b0;                           // 未命中
            predicted_target = 32'h00000000;          // 默认目标地址（无效）
        end
    end

    //==========================================================================
    // BTB更新逻辑（同步逻辑）
    // 当分支实际跳转时，将目标地址缓存到BTB
    //==========================================================================

    integer i;  // 循环变量
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // 复位时清除所有条目
            for (i = 0; i < BTB_ENTRIES; i = i + 1) begin
                valid[i] <= 1'b0;                   // 所有条目无效
                tag_array[i] <= 0;                  // 标签清零
                target_array[i] <= 32'h00000000;    // 目标地址清零
            end
        end else if (update_enable && branch_taken) begin
            // 条件：遇到分支指令且分支实际跳转
            // 此时缓存分支目标地址

            valid[update_index] <= 1'b1;            // 设置条目有效
            tag_array[update_index] <= update_tag;  // 存储标签
            target_array[update_index] <= actual_target; // 存储目标地址
        end
    end

endmodule