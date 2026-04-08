//============================================================================
// 文件名: tb_core.v
// 功能描述: CPU核心测试台（Testbench）- VCS+Verdi 版本
//
// 本测试台专为 VCS + Verdi 联合仿真设计，功能包括：
//   1. 生成 FSDB 波形文件供 Verdi 查看
//   2. 监控关键寄存器和流水线状态
//   3. 自动检测仿真结束条件
//   4. 提供详细的仿真日志输出
//
// 使用方法：
//   1. 编译：vcs -full64 -fsdb -debug_access+all +v2k -sverilog \
//            -kdb -lca -timescale=1ns/1ps \
//            +incdir+rtl -f rtl/file.f -top tb_core
//   2. 运行：./simv
//   3. 查看波形：verdi -sv -f rtl/file.f -ssf tb_core.fsdb
//
// 作者: vlsienthusiast00x
// 适用对象: RISC-V CPU 初学者
//============================================================================

module tb_core;

    //==========================================================================
    // 测试台参数配置
    //==========================================================================

    // 仿真时间参数
    parameter CLOCK_PERIOD = 10;      // 时钟周期 (ns)，对应 100MHz
    parameter MAX_CYCLES   = 10000;   // 最大仿真周期数（防止死循环）
    parameter HALT_ADDR    = 32'h10;  // 停止地址（跳转到此处表示程序结束）

    //==========================================================================
    // 测试台信号
    //==========================================================================

    reg  clk;               // 时钟信号
    reg  rst;               // 复位信号
    wire [31:0] x5_debug;   // 调试信号

    //--- 仿真控制信号 ---
    integer cycle_count;    // 周期计数器
    reg  simulation_done;   // 仿真结束标志
    reg  halt_detected;     // 检测到停止指令

    //==========================================================================
    // CPU核心实例化
    //==========================================================================

    core uut (
        .clk(clk),
        .rst(rst)
        // .x5_debug(x5_debug)  // 如果 core.v 中有此端口，取消注释
    );

    //==========================================================================
    // 时钟生成
    //==========================================================================

    initial begin
        clk = 0;
        forever #(CLOCK_PERIOD/2) clk = ~clk;
    end

    //==========================================================================
    // 复位和仿真控制
    //==========================================================================

    initial begin
        //--- 复位阶段 ---
        rst = 1;                     // 复位有效
        cycle_count = 0;
        simulation_done = 0;
        halt_detected = 0;

        // 等待几个周期确保复位稳定
        repeat(3) @(posedge clk);

        //--- 释放复位 ---
        rst = 0;
        $display("========================================");
        $display("[%0t] Reset released, simulation starts", $time);
        $display("========================================");

        //--- 波形文件生成 ---
        // FSDB 文件生成（Verdi 专用）
        $fsdbDumpfile("tb_core.fsdb");              // 指定波形文件名
        $fsdbDumpvars(0, tb_core);                   // dump 所有信号
        // $fsdbDumpvars(1, tb_core.uut);             // 只 dump CPU 内部（层级1）
        // $fsdbDumpvars(2, tb_core.uut.if_stage_inst); // 只 dump IF 阶段

        //--- 启用 SVA (SystemVerilog Assertions) dump ---
        $fsdbDumpSVA;

        //--- 运行监控 ---
        // 等待仿真结束或超时
        wait(simulation_done || halt_detected || cycle_count >= MAX_CYCLES);

        //--- 结束仿真 ---
        if (halt_detected) begin
            $display("========================================");
            $display("[%0t] HALT instruction detected at cycle %0d", $time, cycle_count);
            $display("Simulation completed successfully!");
            $display("========================================");
        end else if (simulation_done) begin
            $display("========================================");
            $display("[%0t] Simulation finished at cycle %0d", $time, cycle_count);
            $display("========================================");
        end else begin
            $display("========================================");
            $display("[%0t] TIMEOUT reached at cycle %0d", $time, cycle_count);
            $display("Simulation stopped due to timeout!");
            $display("========================================");
        end

        $fsdbFlush;      // 刷新波形文件
        $finish;         // 结束仿真
    end

    //==========================================================================
    // 周期计数器
    //==========================================================================

    always @(posedge clk) begin
        if (!rst) begin
            cycle_count = cycle_count + 1;

            // 每100周期打印一次进度
            if (cycle_count % 100 == 0) begin
                $display("[%0t] Running... cycle = %0d", $time, cycle_count);
            end
        end
    end

    //==========================================================================
    // 流水线状态监控
    // 监控关键信号，用于调试和验证
    //==========================================================================

    //--- PC 监控 ---
    always @(posedge clk) begin
        if (!rst) begin
            // 监控 PC 变化（如果有暴露的端口）
            // $display("[%0t] PC = %h, Instr = %h", $time, uut.pc_curr, uut.ram_out);
        end
    end

    //--- 分支预测监控 ---
    always @(posedge clk) begin
        if (!rst && uut.branch_taken_EX) begin
            $display("[%0t] Branch at PC=%h, taken=%b, target=%h",
                     $time, uut.pc_ID_EX, uut.branch_taken_EX, uut.jump_target_EX);
        end
    end

    //--- 跳转监控 ---
    always @(posedge clk) begin
        if (!rst && (uut.jump_EX || uut.jump_r_EX)) begin
            $display("[%0t] Jump: JAL=%b, JALR=%b, target=%h",
                     $time, uut.jump_EX, uut.jump_r_EX, uut.jump_target_EX);
        end
    end

    //--- 冒险检测监控 ---
    always @(posedge clk) begin
        if (!rst) begin
            if (uut.stall) begin
                $display("[%0t] Pipeline stalled (Load-Use hazard)", $time);
            end
            if (uut.flush) begin
                $display("[%0t] Pipeline flushed (Control hazard)", $time);
            end
        end
    end

    //==========================================================================
    // 自动结束检测
    // 检测程序是否执行到结束点
    //==========================================================================

    //--- 检测无限循环 (j end) ---
    // 当连续多次跳转到同一地址时，认为程序结束
    reg [31:0] last_jump_addr;
    integer same_jump_count;

    always @(posedge clk) begin
        if (!rst && uut.branch_taken_EX) begin
            if (uut.jump_target_EX == last_jump_addr) begin
                same_jump_count = same_jump_count + 1;
                if (same_jump_count >= 5) begin
                    halt_detected = 1;
                    $display("[%0t] Infinite loop detected at address %h",
                             $time, last_jump_addr);
                end
            end else begin
                same_jump_count = 0;
            end
            last_jump_addr <= uut.jump_target_EX;
        end
    end

    //==========================================================================
    // 用户交互接口
    // 可以通过 $finish 手动结束仿真
    //==========================================================================

    //--- 键盘中断检测（可选）---
    initial begin
        // 某些仿真器支持键盘输入检测
        // 例如按 Ctrl+C 可以中断仿真
    end

    //==========================================================================
    // 最终报告
    //==========================================================================

    final begin
        $display("========================================");
        $display("Simulation Summary:");
        $display("  Total cycles: %0d", cycle_count);
        $display("  Clock frequency: %0d MHz", 1000/CLOCK_PERIOD);
        $display("========================================");
    end

endmodule