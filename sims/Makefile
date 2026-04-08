# ==============================
# VCS + Verdi 联合仿真 Makefile
# RISC-V RV32IMC 流水线 CPU
# ==============================

# 工具路径
VCS     = vcs
VERDI   = verdi
DVE     = dve
VPD2FSDB = /home/synopsys/verdi/Verdi_O-2018.09-SP2/bin/vpd2fsdb

# 文件列表
SRC_FILES = filelist.f

# 编译选项
VCS_COMPILE_OPTS = \
	-full64 \
	-sverilog \
	-timescale=1ns/1ps \
	-debug_access+all \
	-kdb \
	-top tb_core \
	-l compile.log \
	-LDFLAGS -Wl,--no-as-needed

# 仿真选项
VCS_RUN_OPTS = \
	-l sim.log

# 默认目标
.PHONY: all compile simulate view verdi clean help

all: compile simulate

# 编译设计
compile:
	env -u LD_LIBRARY_PATH -u VERDI_HOME $(VCS) $(VCS_COMPILE_OPTS) -f $(SRC_FILES)

# 运行仿真
simulate:
	./simv $(VCS_RUN_OPTS)

# 启动 DVE 查看 VPD 波形
view:
	$(DVE) -vpd wave.vpd &

# VPD 转 FSDB
wave.fsdb: wave.vpd
	$(VPD2FSDB) wave.vpd -o wave.fsdb

# 启动 Verdi 查看 FSDB 波形
verdi: wave.fsdb
	$(VERDI) -sv -f $(SRC_FILES) -ssf wave.fsdb &

# 清理生成文件
clean:
	rm -rf simv* csrc/ vc_hdrs.h ucli.key urgReport/ *.log *.vcd *.vpd *.fsdb *.daidir DVEfiles/ verdiLog/ novos.* *.vp *.key *.vdb vpd2fsdbLog/

# 重新编译并仿真
rerun: clean all

# 帮助信息
help:
	@echo "=========================================="
	@echo "VCS + Verdi 联合仿真 Makefile 使用说明"
	@echo "=========================================="
	@echo ""
	@echo "可用目标:"
	@echo "  all        - 编译并运行仿真（默认）"
	@echo "  compile    - 仅编译 Verilog 设计"
	@echo "  simulate   - 运行仿真（需先编译）"
	@echo "  view       - 启动 DVE 查看 VPD 波形"
	@echo "  verdi      - VPD转FSDB后用Verdi查看波形"
	@echo "  rerun      - 清理后重新编译并仿真"
	@echo "  clean      - 清理仿真生成文件"
	@echo "  help       - 显示此帮助信息"
	@echo ""
	@echo "波形文件: wave.vpd (VPD), wave.fsdb (FSDB)"
	@echo "日志文件: compile.log, sim.log"
	@echo "=========================================="