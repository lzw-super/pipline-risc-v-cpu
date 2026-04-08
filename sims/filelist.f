# ==============================
# VCS/Verdi 文件列表 (filelist.f)
# RISC-V RV32IMC 流水线 CPU
# ==============================
# 注意：VCS文件列表不支持//风格注释，使用#作为注释符

# 核心模块
../rtl/core.v
../rtl/if_stage.v
../rtl/id_stage.v
../rtl/ex_stage.v

# 内存模块
../rtl/data_mem.v

# 冒险处理模块
../rtl/forwarding_unit.v
../rtl/hdu.v

# 分支预测模块
../rtl/branch_predictor.v
../rtl/btb.v

# 压缩指令支持
../rtl/c_decoder.v

# 测试台
../rtl/tb_core.v