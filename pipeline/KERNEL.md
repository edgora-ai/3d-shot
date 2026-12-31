# 系统内核：asset_factory

> **由 `kernel.yaml` 生成（内核元模型 v2），不要手改。** 改内核就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **状态：** 已确认 · 2026-12-31 · 元素 19 · 待决问题 0 · 未经人确认 0
> **给 AI：** 紧凑版：每一行都是硬约束，用编号引用；肉体可自由实现，其余只能提议修改；代码要和锚点配对。

## 0. 维度

| 维度 | 状态 | | 维度 | 状态 |
| --- | --- | --- | --- | --- |
| K1 术语 | 已定 | | K8 失败语义 | 已定 |
| K2 实体与数据 | 已定 | | K9 对外契约 | 已定 |
| K3 边界 | 已定 | | K10 外部依赖 | 已定 |
| K4 状态与迁移 | 不适用：离线批处理流水线，无持久化状态机 | | K11 数据生命周期 | 已定 |
| K5 不变量 | 已定 | | K12 质量约束 | 已定 |
| K6 权限与归属 | 已定 | | K13 验收例子 | 已定 |
| K7 一致性与并发 | 已定 | |  |  |

## 1. 系统做什么

提供离线 Blender 5.2 无头建模/6-DOF Socket 注入流水线，以及一键顺序执行的 Metal 4 Golden Baseline 视觉像素回归门禁。

**刻意不做（边界）：** 禁止并发启动多个 Metal 4 渲染窗口以免 Apple Silicon 驱动超时；禁止生成 .pyc / __pycache__ 污染仓库（一律使用 python3 -B）；不参与游戏运行时逻辑执行

### 核心场景（用户旅程）

- **S1 资产标准化导出与 Golden Baseline 视觉回归**（pipeline_bot）：`build_glb_asset` → `run_golden_regression` ⇒ 输出 0 占位、带 6-DOF Socket 的成品 GLB 且视觉回归在阈值内 PASS

## 2. 名词：系统是什么

### K1 术语

_（无）_

### K2 值类型

| 值类型 | 语义 | 说明 | 锚点 |
| --- | --- | --- | --- |
| `DiffPercent` | decimal；单位 %；范围 0..100 | 相对 Golden Baseline 发生显著像素变化的占比 | `qa/run_golden_regression.py::run_slice` |

### K2 对象

| 对象 | 属性（键加粗） | 模块 | 持久化 | 锚点 |
| --- | --- | --- | --- | --- |
| `RegressionRun` | **slice_name: string** [immutable] · max_diff_pct: DiffPercent · passed: bool | qa_regression | 否 | `qa/run_golden_regression.py::run_slice` |

### K3 边界

| 模块 | 层 | 负责 | 路径 | 可以依赖（白名单） |
| --- | --- | --- | --- | --- |
| `blender_builders` | 树枝 | 构建武器、角色、道具、建筑与载具并注入 6-DOF Socket_* 空节点 | `blender/` | qa_regression |
| `qa_regression` | 内核 | 顺序驱动 Metal 4 截帧并执行 Golden Baseline 像素比对 | `qa/` | （不依赖任何模块） |

## 3. 动词：系统怎么变

### K4 状态与迁移

不适用：离线批处理流水线，无持久化状态机

### 动作

| 动作 | 做什么 | 作用于 | 效果 | 前置 | 调用 | 模块 | 锚点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `build_glb_asset()` | 调用 Blender 5.2 生成高模资产并注入必需 Socket_* 空节点 | RegressionRun | [编排] | — | blender_cli, engine_contracts | blender_builders | `blender/build_c4_charge_pro.py::build` |
| `run_golden_regression()` | 顺序拉起 Godot Metal 4 截帧并与锁定基准像素逐帧比对 | RegressionRun | 创建 RegressionRun；改 RegressionRun.max_diff_pct, RegressionRun.passed | I1 | engine_contracts | qa_regression | `qa/run_golden_regression.py::main` |

### K5 规则

| 编号 | 类型 | 规则 | 约束 | 为什么 | 由什么强制 |
| --- | --- | --- | --- | --- | --- |
| I1 | 前置 | 确定性姿态/动作切片 max_changed_pct 必须 <= 1.00% | RegressionRun.max_diff_pct | — | `qa/run_golden_regression.py::run_slice` |

### K6 权限与归属

| 角色 | 类型 | 是谁 | 能触发的动作 |
| --- | --- | --- | --- |
| `pipeline_bot` | external | 在离线构建期执行 Blender 导出与视觉回归 CLI 的自动化角色 | build_glb_asset, run_golden_regression |

### K7 一致性与并发

| 动作 | 原子 | 幂等键 | 并发控制 |
| --- | --- | --- | --- |
| `build_glb_asset` | 是 | natural | — |
| `run_golden_regression` | 是 | natural | — |

### K8 失败语义

| 编号 | 动作 | 原因 | 系统行为 | 对象停在 | 用户看到 | 错误类型 |
| --- | --- | --- | --- | --- | --- | --- |
| F1 | build_glb_asset | unavailable（blender_cli） | fail | — | Blender CLI 不可用或脚本异常时以非零码退出阻断入库 | `blender/build_c4_charge_pro.py::build` |
| F2 | run_golden_regression | rejected（engine_contracts）（违反 I1） | fail | — | 输出 REGRESSED 切片名与超标像素占比并返回退出码 2 | `qa/run_golden_regression.py::main` |
| F3 | build_glb_asset | invalid（engine_contracts） | fail | — | 导出资产缺少必需 6-DOF Socket 时在 Gate 1 被阻断 | `blender/build_c4_charge_pro.py::build` |

## 4. 承诺：对外承诺了什么（不可逆）

### K9 对外契约

| 契约 | 形式 | 暴露 | 唯一来源 | 兼容策略 | 谁在依赖 |
| --- | --- | --- | --- | --- | --- |
| `golden_gate_cli` | cli | build_glb_asset, run_golden_regression | `qa/run_golden_regression.py` | 只增不改 | ci, human_qa |

### K10 外部依赖

| 依赖 | 用途 | 我们的假设 | 端口（只许在这里用） | 包 | 失效时 | 可替换 |
| --- | --- | --- | --- | --- | --- | --- |
| `blender_cli` | 离线 3D 建模、材质与 6-DOF Socket 空节点导出工具 | 仅构建期运行，运行时零依赖 | `blender/` | blender-5.2 | F1 | 容易 |
| `engine_contracts` | 遵循 engine_core 定义的 6-DOF Socket 命名与清单 Schema | — | `qa/` | — | F2, F3 | 困难 |

### K11 数据生命周期

已定

### K12 质量约束

| 编号 | 指标 | 阈值 | 约束谁 | 怎么测 |
| --- | --- | --- | --- | --- |
| N1 | .pyc 文件数量与单进程 Metal 4 执行稳定性 | PYC_COUNT == 0 且切片顺序执行超时率 0% | blender_builders, qa_regression | `qa/run_golden_regression.py` |

## 5. 证据：怎么知道它是对的

### K13 验收例子（测试在 `tests/acceptance/`，测试名或注释里带编号）

**主场景用例**

- **E1** [S1] 给定姿态/动作切片经代码重构后重跑回归，当 `run_golden_regression`，则逐帧比对 Golden Baseline，max_changed_pct <= 1.00% 返回 PASS。（验证 I1）
- **E2** [S1] 给定某切片像素差异超过 1.00% 红线，当 `run_golden_regression`，则触发 F2 标记 REGRESSED 并返回非零退出码。（验证 I1 · 演示 F2）

**边缘与异常用例**

- **E3** 给定离线运行 C4 或武器 Blender 构建脚本，当 `build_glb_asset`，则输出带必需 Socket_* 空节点的成品 GLB。

## 6. 肉体（可以整块重新生成）

只要满足以上各节，下面这些模块的内部实现由 AI 决定；验收看行为，不审实现：`blender_builders`（blender/）。

## 7. 与“平均项目”不同的决定

_（无）_

## 8. 决定

### 待决问题

_（无）_
