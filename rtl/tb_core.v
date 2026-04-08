//============================================================================
// 文件名: tb_core.v
// 功能描述: CPU核心测试台（Testbench）
//
// 本测试台使用 VPD 格式波形（VCS 原生格式）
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

    //==========================================================================
    // 测试台信号
    //==========================================================================

    reg  clk;               // 时钟信号
    reg  rst;               // 复位信号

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
        rst = 1;
        cycle_count = 0;
        simulation_done = 0;
        halt_detected = 0;

        repeat(3) @(posedge clk);

        //--- 释放复位 ---
        rst = 0;
        $display("========================================");
        $display("[%0t] Reset released, simulation starts", $time);
        $display("========================================");

        //--- VPD 波形文件生成 ---
        $vcdplusfile("wave.vpd");
        $vcdpluson(0, tb_core);
        $vcdplusmemon;

        //--- 运行监控 ---
        wait(simulation_done || halt_detected || cycle_count >= MAX_CYCLES);

        //--- 结束仿真 ---
        if (halt_detected) begin
            $display("========================================");
            $display("[%0t] HALT at cycle %0d", $time, cycle_count);
            $display("========================================");
        end else if (simulation_done) begin
            $display("========================================");
            $display("[%0t] Simulation finished at cycle %0d", $time, cycle_count);
            $display("========================================");
        end else begin
            $display("========================================");
            $display("[%0t] TIMEOUT at cycle %0d", $time, cycle_count);
            $display("========================================");
        end

        $vcdplusclose;
        $finish;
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