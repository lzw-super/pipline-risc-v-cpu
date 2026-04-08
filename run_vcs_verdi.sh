#!/bin/bash
#============================================================================
# 文件名: run_vcs_verdi.sh
# 功能描述: VCS + Verdi 联合仿真脚本
#
# 使用方法:
#   ./run_vcs_verdi.sh compile    # 编译
#   ./run_vcs_verdi.sh sim        # 运行仿真
#   ./run_vcs_verdi.sh verdi      # 打开 Verdi
#   ./run_vcs_verdi.sh all        # 编译+仿真+打开Verdi
#   ./run_vcs_verdi.sh clean      # 清理
#
# 作者: vlsienthusiast00x
#============================================================================

#============================================================================
# 颜色定义（用于终端输出美化）
#============================================================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

#============================================================================
# 配置变量
#============================================================================
FILE_LIST="rtl/file.f"
TOP_MODULE="tb_core"
WAVE_FILE="tb_core.fsdb"
SIM_EXEC="simv"
LOG_FILE="vcs.log"

#============================================================================
# 环境检查
#============================================================================
check_environment() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}Checking environment...${NC}"
    echo -e "${BLUE}========================================${NC}"

    # 检查 VCS
    if ! command -v vcs &> /dev/null; then
        echo -e "${RED}Error: VCS not found!${NC}"
        echo -e "${YELLOW}Please ensure VCS is installed and VCS_HOME is set.${NC}"
        exit 1
    else
        echo -e "${GREEN}VCS found: $(which vcs)${NC}"
    fi

    # 检查 Verdi
    if ! command -v verdi &> /dev/null; then
        echo -e "${YELLOW}Warning: Verdi not found!${NC}"
        echo -e "${YELLOW}Waveform viewing may not work.${NC}"
    else
        echo -e "${GREEN}Verdi found: $(which verdi)${NC}"
    fi

    # 检查 NOVAS_HOME
    if [ -z "$NOVAS_HOME" ]; then
        echo -e "${YELLOW}Warning: NOVAS_HOME not set!${NC}"
    else
        echo -e "${GREEN}NOVAS_HOME: $NOVAS_HOME${NC}"
    fi

    echo ""
}

#============================================================================
# 编译函数
#============================================================================
compile() {
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}Compiling with VCS...${NC}"
    echo -e "${GREEN}========================================${NC}"

    # VCS 编译命令
    vcs -full64 \
        -fsdb \
        -debug_access+all \
        +v2k \
        -sverilog \
        -kdb \
        -lca \
        -timescale=1ns/1ps \
        +incdir+rtl \
        -top ${TOP_MODULE} \
        -f ${FILE_LIST} \
        -l ${LOG_FILE} \
        -notice \
        -line \
        -vpi

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Compilation successful!${NC}"
        echo -e "Executable: ${SIM_EXEC}"
    else
        echo -e "${RED}Compilation failed!${NC}"
        echo -e "${YELLOW}Check ${LOG_FILE} for details.${NC}"
        exit 1
    fi
}

#============================================================================
# 运行仿真函数
#============================================================================
run_sim() {
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}Running simulation...${NC}"
    echo -e "${GREEN}========================================${NC}"

    if [ ! -f "${SIM_EXEC}" ]; then
        echo -e "${RED}Error: ${SIM_EXEC} not found!${NC}"
        echo -e "${YELLOW}Please run './run_vcs_verdi.sh compile' first.${NC}"
        exit 1
    fi

    ./${SIM_EXEC}

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}Simulation completed!${NC}"
        echo -e "Wave file: ${WAVE_FILE}"
    else
        echo -e "${RED}Simulation failed!${NC}"
        exit 1
    fi
}

#============================================================================
# 打开 Verdi 函数
#============================================================================
open_verdi() {
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}Opening Verdi...${NC}"
    echo -e "${GREEN}========================================${NC}"

    if [ ! -f "${WAVE_FILE}" ]; then
        echo -e "${YELLOW}Warning: ${WAVE_FILE} not found!${NC}"
        echo -e "${YELLOW}Opening Verdi without waveform file.${NC}"
    fi

    verdi -sv \
          -f ${FILE_LIST} \
          -ssf ${WAVE_FILE} \
          -nologo &

    echo -e "${GREEN}Verdi opened successfully!${NC}"
}

#============================================================================
# 清理函数
#============================================================================
clean() {
    echo -e "${YELLOW}========================================${NC}"
    echo -e "${YELLOW}Cleaning up...${NC}"
    echo -e "${YELLOW}========================================${NC}"

    rm -f ${SIM_EXEC}
    rm -f *.fsdb
    rm -f *.log
    rm -f *.key
    rm -f *.vpd
    rm -f *.vdb
    rm -rf DVEfiles/
    rm -rf csrc/
    rm -rf simv.daidir/
    rm -rf .vcs_object_cache/
    rm -rf .verdi_object_cache/

    echo -e "${GREEN}Clean completed!${NC}"
}

#============================================================================
# 帮助信息
#============================================================================
show_help() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}VCS + Verdi Simulation Script${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
    echo "Usage: ./run_vcs_verdi.sh [command]"
    echo ""
    echo "Commands:"
    echo "  compile    - Compile Verilog files with VCS"
    echo "  sim        - Run simulation"
    echo "  verdi      - Open Verdi waveform viewer"
    echo "  all        - Compile, simulate, and open Verdi"
    echo "  clean      - Clean all generated files"
    echo "  help       - Show this help message"
    echo ""
    echo "Examples:"
    echo "  ./run_vcs_verdi.sh compile"
    echo "  ./run_vcs_verdi.sh all"
    echo ""
    echo -e "${BLUE}========================================${NC}"
}

#============================================================================
# 主程序
#============================================================================
case "$1" in
    compile)
        check_environment
        compile
        ;;
    sim)
        run_sim
        ;;
    verdi)
        open_verdi
        ;;
    all)
        check_environment
        compile
        run_sim
        open_verdi
        ;;
    clean)
        clean
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${YELLOW}Unknown command: $1${NC}"
        show_help
        exit 1
        ;;
esac