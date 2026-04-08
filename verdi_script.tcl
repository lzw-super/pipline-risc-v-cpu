#============================================================================
# 文件名: verdi_script.tcl
# 功能描述: Verdi 自动化脚本
#
# 使用方法:
#   verdi -sv -f rtl/file.f -ssf tb_core.fsdb -exec verdi_script.tcl
#
# 这个脚本在 Verdi 启动后自动执行以下操作：
#   1. 添加常用信号到波形窗口
#   2. 设置时间轴格式
#   3. 配置信号显示格式
#
# 作者: vlsienthusiast00x
#============================================================================

#============================================================================
# 全局设置
#============================================================================

# 设置时间单位
ns

# 设置信号显示格式
# 16进制显示
config line valuehex on

# 设置波形窗口样式
config wave background white
config wave grid on

#============================================================================
# 添加信号到波形窗口
#============================================================================

# 添加顶层测试台信号
add wave -group "Testbench" tb_core/clk
add wave -group "Testbench" tb_core/rst
add wave -group "Testbench" tb_core/cycle_count
add wave -group "Testbench" tb_core/simulation_done

# 添加 CPU 核心信号
add wave -group "CPU Core" -divider "Control"
add wave -group "CPU Core" tb_core/uut/flush
add wave -group "CPU Core" tb_core/uut/stall

# IF 阶段
add wave -group "IF Stage" -divider "PC"
add wave -group "IF Stage" tb_core/uut/pc_curr
add wave -group "IF Stage" tb_core/uut/pc_next
add wave -group "IF Stage" tb_core/uut/ram_out

# ID 阶段
add wave -group "ID Stage" -divider "Decode"
add wave -group "ID Stage" tb_core/uut/instr_ID
add wave -group "ID Stage" tb_core/uut/pc_ID
add wave -group "ID Stage" tb_core/uut/opcode
add wave -group "ID Stage" tb_core/uut/rs1
add wave -group "ID Stage" tb_core/uut/rs2
add wave -group "ID Stage" tb_core/uut/rd
add wave -group "ID Stage" tb_core/uut/imm
add wave -group "ID Stage" -divider "Control Signals"
add wave -group "ID Stage" tb_core/uut/regwrite
add wave -group "ID Stage" tb_core/uut/memread
add wave -group "ID Stage" tb_core/uut/memwrite
add wave -group "ID Stage" tb_core/uut/branch

# EX 阶段
add wave -group "EX Stage" -divider "ALU"
add wave -group "EX Stage" tb_core/uut/alu_A
add wave -group "EX Stage" tb_core/uut/alu_B
add wave -group "EX Stage" tb_core/uut/alu_result
add wave -group "EX Stage" tb_core/uut/alu_control
add wave -group "EX Stage" -divider "Branch"
add wave -group "EX Stage" tb_core/uut/branch_taken_EX
add wave -group "EX Stage" tb_core/uut/jump_target_EX

# MEM 阶段
add wave -group "MEM Stage" -divider "Memory"
add wave -group "MEM Stage" tb_core/uut/alu_result_MEM
add wave -group "MEM Stage" tb_core/uut/mem_data
add wave -group "MEM Stage" tb_core/uut/rs2_val_MEM

# WB 阶段
add wave -group "WB Stage" -divider "Write Back"
add wave -group "WB Stage" tb_core/uut/rd_WB
add wave -group "WB Stage" tb_core/uut/write_data_core
add wave -group "WB Stage" tb_core/uut/regwrite_WB

# 转发单元
add wave -group "Forwarding" -divider "Control"
add wave -group "Forwarding" tb_core/uut/forwardA
add wave -group "Forwarding" tb_core/uut/forwardB

# 寄存器文件
add wave -group "Register File" tb_core/uut/id_stage_inst/regs

#============================================================================
# 设置信号显示格式
#============================================================================

# 将寄存器文件以十进制显示
wave signaldisplay tb_core/uut/id_stage_inst/regs -radix decimal

#============================================================================
# 运行到时间 0
#============================================================================

run 0

#============================================================================
# 输出提示信息
#============================================================================

puts "========================================"
puts "Verdi script loaded successfully!"
puts "========================================"
puts "Signals have been added to the waveform."
puts "Press 'Run' to start the simulation."
puts "========================================"