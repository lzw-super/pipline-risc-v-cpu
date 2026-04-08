# VCS + Verdi 联合仿真指南

本文档介绍如何使用 VCS 和 Verdi 对 RV32IMC 流水线 CPU 进行仿真验证。

## 目录

1. [环境准备](#环境准备)
2. [快速开始](#快速开始)
3. [详细步骤](#详细步骤)
4. [Verdi 使用技巧](#verdi-使用技巧)
5. [常见问题](#常见问题)

---

## 环境准备

### 必需软件

| 软件 | 版本要求 | 用途 |
|------|----------|------|
| VCS | >= 2017.x | Verilog 编译和仿真 |
| Verdi | >= 2017.x | 波形查看和调试 |

### 环境变量配置

在 `~/.bashrc` 或 `~/.cshrc` 中添加：

```bash
# VCS 环境变量
export VCS_HOME=/path/to/vcs
export PATH=$VCS_HOME/bin:$PATH

# Verdi 环境变量
export NOVAS_HOME=/path/to/verdi
export PATH=$NOVAS_HOME/bin:$PATH

# 许可证服务器
export LM_LICENSE_FILE=port@server
```

### 验证环境

```bash
# 检查 VCS
vcs -help

# 检查 Verdi
verdi -help
```

---

## 快速开始

### 方法一：使用 Makefile

```bash
# 编译
make -f Makefile_vcs compile

# 运行仿真
make -f Makefile_vcs sim

# 打开 Verdi 查看波形
make -f Makefile_vcs verdi

# 一键执行所有步骤
make -f Makefile_vcs all
```

### 方法二：使用 Shell 脚本

```bash
# 添加执行权限
chmod +x run_vcs_verdi.sh

# 编译
./run_vcs_verdi.sh compile

# 运行仿真
./run_vcs_verdi.sh sim

# 打开 Verdi
./run_vcs_verdi.sh verdi

# 一键执行
./run_vcs_verdi.sh all
```

---

## 详细步骤

### 第一步：编译

```bash
vcs -full64 \
    -fsdb \
    -debug_access+all \
    +v2k \
    -sverilog \
    -kdb \
    -lca \
    -timescale=1ns/1ps \
    +incdir+rtl \
    -top tb_core \
    -f rtl/file.f \
    -l vcs.log
```

**编译选项说明：**

| 选项 | 说明 |
|------|------|
| `-full64` | 64位编译 |
| `-fsdb` | 启用 FSDB 波形格式 |
| `-debug_access+all` | 完全调试访问权限 |
| `+v2k` | Verilog-2001 标准 |
| `-sverilog` | 支持 SystemVerilog |
| `-kdb` | 生成 KDB 数据库 |
| `-lca` | 生成 LCA 数据库 |
| `-timescale=1ns/1ps` | 时间精度 |
| `-top tb_core` | 指定顶层模块 |
| `-f rtl/file.f` | 源文件列表 |

### 第二步：运行仿真

```bash
./simv
```

仿真运行后会生成：
- `tb_core.fsdb` - FSDB 波形文件
- 控制台输出仿真日志

### 第三步：查看波形

```bash
verdi -sv -f rtl/file.f -ssf tb_core.fsdb &
```

---

## Verdi 使用技巧

### 快捷键

| 快捷键 | 功能 |
|--------|------|
| `f` | 放大波形 |
| `z` | 缩小波形 |
| `c` | 居中显示 |
| `Ctrl+f` | 搜索信号 |
| `Ctrl+g` | 跳转到指定时间 |
| `Space` | 暂停/继续仿真 |

### 常用操作

1. **添加信号到波形窗口**
   - 在左侧信号列表中选择信号
   - 右键 → Add to Waveform
   - 或拖拽信号到波形窗口

2. **修改信号显示格式**
   - 右键信号 → Set Radix
   - 选择：Binary、Hex、Decimal、Unsigned

3. **添加分隔符**
   - 右键波形窗口 → Add Divider
   - 用于分组显示信号

4. **设置时间标记**
   - 双击波形窗口
   - 添加 Cursor 用于时间测量

### 自动加载脚本

```bash
verdi -sv -f rtl/file.f -ssf tb_core.fsdb -exec verdi_script.tcl
```

这会自动执行 `verdi_script.tcl` 中的配置，包括：
- 添加常用信号
- 设置显示格式
- 配置波形样式

---

## 常见问题

### Q1: VCS 编译报错 "undefined reference to 'main'"

**原因**：缺少 VCS 运行时库。

**解决**：在编译选项中添加：
```bash
vcs ... -lca -CFLAGS "-lstdc++"
```

### Q2: Verdi 无法打开 FSDB 文件

**原因**：NOVAS_HOME 环境变量未设置。

**解决**：
```bash
export NOVAS_HOME=/path/to/verdi
source $NOVAS_HOME/setup.sh
```

### Q3: 波形文件过大

**原因**：记录了所有信号和全部时间。

**解决**：
1. 只记录需要的层次：
   ```verilog
   $fsdbDumpvars(1, tb_core.uut);  // 只记录 uut 下一层
   ```

2. 限制记录时间：
   ```verilog
   initial begin
       #1000;  // 延迟开始记录
       $fsdbDumpfile("tb_core.fsdb");
       $fsdbDumpvars(0, tb_core);
   end
   ```

### Q4: 仿真卡住不动

**原因**：可能是程序进入无限循环或死锁。

**解决**：
1. 使用 tb_core.v 中的自动检测功能
2. 设置 `MAX_CYCLES` 参数限制最大周期
3. 在 Verdi 中暂停仿真，检查当前状态

### Q5: 如何查看寄存器文件内容？

**方法**：
1. 在 Verdi 中添加 `tb_core/uut/id_stage_inst/regs` 信号
2. 右键 → Expand，展开数组
3. 可以看到 x0-x31 所有寄存器的值

### Q6: 如何修改测试程序？

**方法一**：修改 `rtl/if_stage.v` 中的内存初始化
```verilog
initial begin
    mem[0] = 32'h...;  // 第一条指令
    mem[1] = 32'h...;  // 第二条指令
    ...
end
```

**方法二**：使用 `$readmemh` 从 hex 文件加载
```verilog
initial begin
    $readmemh("program.hex", mem);
end
```

---

## 进阶技巧

### 覆盖率分析

```bash
# 编译时添加覆盖率选项
vcs ... -cm line+cond+branch -cm_dir coverage

# 运行仿真
./simv

# 生成覆盖率报告
urg -dir coverage
```

### 代码覆盖率类型

| 类型 | 说明 |
|------|------|
| `line` | 行覆盖率 |
| `cond` | 条件覆盖率 |
| `branch` | 分支覆盖率 |
| `toggle` | 翻转覆盖率 |
| `fsm` | 状态机覆盖率 |

### 交互式调试

使用 VCS 的 GUI 模式（DVE）：
```bash
vcs ... -gui
```

功能：
- 单步执行
- 设置断点
- 实时修改变量值

---

## 文件说明

```
rv32imc-pipelined-cpu/
├── rtl/
│   ├── core.v              # CPU 顶层模块
│   ├── if_stage.v          # 取指阶段
│   ├── id_stage.v          # 译码阶段
│   ├── ex_stage.v          # 执行阶段
│   ├── data_mem.v          # 数据内存
│   ├── forwarding_unit.v   # 转发单元
│   ├── hdu.v               # 冒险检测单元
│   ├── branch_predictor.v  # 分支预测器
│   ├── btb.v               # 分支目标缓冲
│   ├── c_decoder.v         # 压缩指令解码器
│   ├── tb_core.v           # 测试台（VCS+Verdi版）
│   └── file.f              # 源文件列表
├── Makefile_vcs            # VCS 编译 Makefile
├── run_vcs_verdi.sh        # 运行脚本
├── verdi_script.tcl        # Verdi 自动化脚本
└── VCS_VERDI_GUIDE.md      # 本文档
```

---

## 参考资料

- [VCS User Guide](https://www.synopsys.com/verification/simulation/vcs.html)
- [Verdi User Guide](https://www.synopsys.com/verification/debug/verdi.html)
- [RISC-V Specification](https://riscv.org/specifications/)