# 内核诊断报告：skywake

> 2026-12-31 · 依据：盘点（`.kernel-map/out/inventory.md`）、GDScript 全仓依赖/契约探针、意图文档（`README.md`、`docs/STUDIO_ARCHITECTURE.md`、`data/skywake/slice_charter_tactical_modes.yaml`）与核心代码审计。

## 0. 一页结论

**最大的三个问题**（按影响排序，意图偏差与契约断层优先于局部实现细节）：

1. **意图与文档严重滞后（已于本次 P0 同步修复）**：原 `README.md` 仍停留在旧版 2.34 km 纯程序化开放世界描述，未覆盖已交付的 CS 5v5 四图爆破、苍穹大逃杀与 Blender 5.2 GLB 管线；原 `slice_charter_tactical_modes.yaml` 仅登记 `de_skyport` 与 900 Draw Calls 预算，未同步 Dust2/Mirage/Inferno 实机指标。`README.md:1`、`data/skywake/slice_charter_tactical_modes.yaml:24`
2. **核心契约“纸面落地、运行时未接线”（本次 P1 重点打通）**：`CoreModeStateController`、`CoreDataSchemas`、`state_matrix.json`、`cs_state_matrix.json` 在改造前均为 `runtime=0`（仅被单测验证，未接管 `game.gd` 32 个裸布尔开关与运行时数据加载），且 `cs_state_matrix.json`（8 态）与 `CoreDefusalRules.Phase`（6 态）存在状态机分叉。`core/character/mode_state_controller.gd:1`、`core/tactical/defusal_rules.gd:8`
3. **局部结构债集中于 CS 循环依赖与 2 个根目录超长脚本（本次 P1 彻底清零）**：CS 5v5 子系统存在 7 组双向循环引用（主要围绕 `CSDefusal` 与 `CSMapBuilder`/`CSDrops`），根目录 `avatar.gd`（1,443 LOC）与 `ecology.gd`（1,485 LOC）突破 1,200 LOC 架构红线。`games/skywake/cs_defusal.gd:1`、`avatar.gd:1`、`ecology.gd:1`

**你现在只需要读：** `KERNEL.md`（由 `kernel.yaml` 自动生成，24 KB 以内紧凑版），重点审阅第 1 节“系统做什么 / 核心场景”与第 8 节“决定”。要以图查看、修改或确认内核，运行：

```bash
python3 /Users/ahoo/.t3-server/userdata/providers/antigravity/ac0a3dfd6dddb20962cecff6ee5fe65e19d3923be20e52c5ab52ff877f7e4c32/config/skills/kernel-map/scripts/kernel_studio.py --root .
```

**建议的下一步：** Q1（拆为 5 子系统无环内核地图：`engine_core` / `cs_defusal` / `battle_royale` / `open_world` / `asset_factory`）与 Q5（按 M1 Pro Metal 4 实测锁定 `de_skyport <= 900`、经典建筑三图 `<= 4000` Draws 且死守 `>= 60 FPS`）均已按用户裁决锁定并切为 `confirmed`，全部 6 份内核（1 根地图 + 5 子系统）通过 `kernel_model.py validate` 0 错误 / 0 缺口校验。

## 1. 地图与重构前后指标对照

| 指标 | 重构前基线 | P0+P1 落地后（已实测） |
| --- | --- | --- |
| 结构化内核 (`kernel.yaml` / `KERNEL.md`) | 无 | **5 子系统无环内核地图（confirmed）：0 错误 · 0 缺口；根图 5.2 KB，各子核 6.9–12.9 KB** |
| 全仓循环依赖（2-cycle / Tarjan SCC） | **7 组（全部在 CS 子系统）** | **0 组（严格 DAG）** |
| 全仓超 1,200 LOC 运行时脚本 | **2 个**（`avatar.gd` 1442 / `ecology.gd` 1484） | **0 个**（最大 `island.gd` 1169；`avatar` 1119 / `ecology` 1079 / `cs_defusal` 978） |
| `core/` 反向依赖 `games/` 或根目录 | 0 | **0** |
| `CoreModeStateController` + `state_matrix.json` 运行时接线 | `runtime = 0`（仅单测） | **已接管 `game.gd` + 控制器，0 未处理钩子** |
| `CoreDataSchemas` 运行时接线 | `runtime = 0`（仅单测） | **启动校验清单/反应矩阵 + CS 武器目录校验** |
| `cs_state_matrix.json` vs `CoreDefusalRules.Phase` | 分叉（8 态 vs 6 态） | **严格 1-to-1 统一（8 态含 `PLANTING`/`DEFUSING` + `cancel_bomb_action`）** |
| `progress.gd` 存档版本契约 | 无 `schema_version` | **`SCHEMA_VERSION := 2` 向后兼容只增迁移** |
| `game_audit.py . --strict` | 0 error / 0 warn（未标 2 超长老文件为 error） | **0 error(s) / 0 warn(s)**（104 运行时脚本，53,421 LOC） |
| 7 大无头测试套件总计 | 458 / 458 | **468 / 468 全绿（0 failures）** |

| 层 | 位置 | 规模（重构后） |
| --- | --- | --- |
| 内核 | `core/contracts/`, `core/qa/`, `core/tactical/`, `core/ik/`, `core/world/`, `core/character/` | 13 文件 / 2,838 LOC（0 反向依赖） |
| 边界 | 严格单向：`core/` 零反向依赖；`games/skywake/` 依赖 `core/` 与 `data/skywake/`；`game.gd` 编排三大模式 | — |
| 树枝 | `cs_defusal`（含 `cs_state.gd` 共享状态基类）、`battle_royale`、`open_world` | 47 文件 / 23,550 LOC |
| 肉体 | 根目录遗留实现与表现胶水脚本（0 个超 1,200 LOC） | 39 文件 / 25,922 LOC |
| 共享件 | `progress.gd`、`data/skywake/`、`pipeline/` | 离线管线 + 带 `schema_version` 存档配置 |

**内核模型：** 根系统地图（[kernel.yaml](file:///Users/ahoo/workspace/3d-shot/kernel.yaml)）+ 5 子系统内核（`core/`、`games/cs_defusal/`、`games/battle_royale/`、`games/skywake/`、`pipeline/`）全部 **0 错误 · 0 缺口 · 0 跨系统环（S1–S10 全通过）**，状态均已锁定为 `confirmed`。

## 2. 头号诊断：意图对照（代码事实 vs README / 宪章）

> 依据：`README.md`、`docs/STUDIO_ARCHITECTURE.md`、`data/skywake/slice_charter_tactical_modes.yaml`、`data/skywake/cs_state_matrix.json`

### 代码实现了，但超出或滞后于旧文档

| 代码里的东西 | 代码位置 | 偏离说明 | 对应决定与处理 |
| --- | --- | --- | --- |
| CS 5v5 四张经典爆破图（Dust2/Mirage/Inferno/Skyport）与大逃杀 | `games/skywake/cs_classic_maps.gd`、`royale.gd` | 旧 `README.md` 完全未提及，且旧宪章仅写 `de_skyport` | 已更新 `README.md` 与 `slice_charter_tactical_modes.yaml` |
| 4 大玩法共用单一 `game.gd`（53k LOC 仓库） | `game.gd:1` | 单壳承载 CS、吃鸡、开放世界、旧局域网联机，认知负担高 | `Q1` 待人裁决：保持单仓聚焦，还是拆多系统地图 |

### 初心/架构规格要求了，但运行时曾未接线

| 规格要求 | 文档位置 | 改造前现状 | 对应处理 |
| --- | --- | --- | --- |
| `CoreModeStateController` 接管姿态切换与清理钩子 | `docs/STUDIO_ARCHITECTURE.md`、`data/skywake/state_matrix.json` | 仅单测调用（`runtime=0`），`game.gd` 仍用 32 个裸布尔 | `Q2=A`：P1 接入 `game.gd` + 控制器运行时驱动 |
| `CoreDataSchemas` 校验外置 JSON 配置 | `core/contracts/data_schemas.gd` | 仅单测调用（`runtime=0`） | P1 接入启动期配置与资产清单校验 |
| 全仓单脚本 `<= 1200 LOC` | `slice_charter_tactical_modes.yaml:27` | `avatar.gd` 1,443 LOC、`ecology.gd` 1,485 LOC 超线 | `Q3=A`：P1 拆分为 `<= 1,100 LOC` |

## 3. 内核问题

| 类型 | 问题 | 证据 | 处置 |
| --- | --- | --- | --- |
| 状态机分叉 | `cs_state_matrix.json` 定义 8 态（含 `PLANTING`/`DEFUSING`），`CoreDefusalRules.Phase` 仅 6 态 | `data/skywake/cs_state_matrix.json:4` vs `core/tactical/defusal_rules.gd:8` | P1 统一为 8 态并提供 `cancel_bomb_action()` 与向后兼容查询 |
| 缺少存档版本号 | `progress.gd` 无 `schema_version` 字段 | `progress.gd:1` | P1 增加 `SCHEMA_VERSION := 2` 向后兼容增量迁移 |

## 4. 树枝与肉体的对齐问题

| 类型 | 问题 | 证据 | 处置 |
| --- | --- | --- | --- |
| 循环依赖 | CS 子系统存在 7 组直接双向循环引用（`CSDefusal <-> 5 子模块`、`CSBotAI <-> CSDrops`、`CSClassicMaps <-> CSMapBuilder`） | `games/skywake/cs_defusal.gd` 等 | P1 抽 `CSMatchState`、事件返回与单向地图派发，清零至 **0** |
| 上帝对象耦合 | `game.gd` 198 个顶层字段、32 个平行布尔，6 个控制器 5,002 次直接读写属性 | `game.gd:1` | P1 接通 `CoreModeStateController` 清理钩子并归类状态结构 |
| 超长脚本 | `avatar.gd`（1,443 LOC）、`ecology.gd`（1,485 LOC） | `avatar.gd`、`ecology.gd` | P1 拆出 `avatar_combat_poses.gd` 与 `ecology_biome_builder.gd` |

## 5. 分诊

| 树枝 / 区域 | 结论 | 理由 | 前提 |
| --- | --- | --- | --- |
| `core/`（3 个核模块） | **保留并加固** | 0 反向依赖、全 <= 1200 LOC，仅需补齐 `CoreDefusalRules` 8 态统一 | 现有 82+ 核心测试全绿 |
| `cs_defusal` | **重构边界后保留** | 视觉已过 V34 盲审 PASS + 120 FPS，抽 `CSMatchState` 破除 7 组循环即可清爽收口 | Golden Baseline 0.000% 回归 |
| `battle_royale` | **保留** | 已贴合 `core/tactical/br_inventory_rules.gd` 与 6-DOF 骨架 | 保持 `cs_and_royale.gd` 全绿 |
| `open_world`（`avatar.gd` / `ecology.gd` / `game.gd`） | **局部拆解 + 冻结老逻辑** | 仅拆分超 1200 LOC 热点并接通状态控制器，稳定老探索/联机代码原地冻结 | `motion`/`session`/`review` 全绿 |

## 6. 已裁决的关键问题（全部 confirmed）

| 编号 | 问题 | 裁决结果 | 落地状态 |
| --- | --- | --- | --- |
| Q1 | 4 大玩法维持单内核还是拆为多系统内核地图？ | **选 B**：拆为 5 子系统无环内核地图 | CS 与吃鸡已物理迁入 `games/cs_defusal/` 与 `games/battle_royale/`，根地图 + 5 子核全 0 错误 |
| Q2 | 开放世界角色姿态切换是否收口到 `CoreModeStateController`？ | **选 A**：运行时接通驱动清理钩子 | 已接入 `game.gd` + 控制器群，`0` 未处理钩子 |
| Q5 | 经典三图实机 1150–3800 Draws（120 FPS）调预算还是写静态合批？ | **选 A**：按实测调经典建筑图预算至 `<= 4000 Draws` 且死守 `>= 60 FPS` | 已写入 `slice_charter_tactical_modes.yaml` 与 `games/cs_defusal/kernel.yaml` |

## 7. 建议的硬约束

- `core/` 目录永久禁止引用 `games/` 或根目录符号（`game_audit.py . --strict` 强阻断）。
- 全仓运行时脚本永久 `<= 1,200 LOC` 且静态缓存脚本必须暴露 `clear_caches()`。
- CS 子系统永久保持 **0 循环依赖**（`CSMatchState` 作为下层共享状态基类，`CSDefusal` 仅做顶层编排）。
- `kernel.yaml` 变更后必须运行 `kernel_model.py validate --root .`（0 错误）与 `render --write` 同步 `KERNEL.md`。
- 视觉与资产改动必须经 Golden Baseline 像素比对与独立盲审 QA 放行。
