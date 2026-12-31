# 系统内核：open_world

> **由 `kernel.yaml` 生成（内核元模型 v2），不要手改。** 改内核就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **状态：** 已确认 · 2026-12-31 · 元素 25 · 待决问题 0 · 未经人确认 0
> **给 AI：** 紧凑版：每一行都是硬约束，用编号引用；肉体可自由实现，其余只能提议修改；代码要和锚点配对。

## 0. 维度

| 维度 | 状态 | | 维度 | 状态 |
| --- | --- | --- | --- | --- |
| K1 术语 | 已定 | | K8 失败语义 | 已定 |
| K2 实体与数据 | 已定 | | K9 对外契约 | 已定 |
| K3 边界 | 已定 | | K10 外部依赖 | 已定 |
| K4 状态与迁移 | 已定 | | K11 数据生命周期 | 已定 |
| K5 不变量 | 已定 | | K12 质量约束 | 已定 |
| K6 权限与归属 | 已定 | | K13 验收例子 | 已定 |
| K7 一致性与并发 | 已定 | |  |  |

## 1. 系统做什么

承载《风屿行者》开放世界主循环控制器群（会话/启动/移动/攀爬/载具/输入/展厅）、风岛生态与角色动作拆分模块，并向 CS 5v5 模式路由入口。

**刻意不做（边界）：** 禁止单控制器脚本超 1200 LOC；禁止绕过 CoreModeStateController 的清理钩子进行开放世界模态切换

### 核心场景（用户旅程）

- **S1 主场景启动校验与多模态探索切换**（player）：`boot_session` → `dispatch_hero_mode` → `launch_cs_mode` ⇒ 启动契约全绿，姿态切换触发全部清理钩子零残留，可无缝切入 CS 5v5

## 2. 名词：系统是什么

### K1 术语

_（无）_

### K2 对象

| 对象 | 属性（键加粗） | 模块 | 持久化 | 锚点 |
| --- | --- | --- | --- | --- |
| `WorldSession` | **session_id: string** [immutable] · mode_state: WorldMode · contracts_verified: bool | session_shell | 否 | `session_controller.gd::SkywakeSessionController` |
| `TacticalRig` | **weapon_id: string** [immutable] · finish_idx: int | world_controllers | 否 | `avatar_tactical_rig.gd::sync_br_weapon` |

### K3 边界

| 模块 | 层 | 负责 | 路径 | 可以依赖（白名单） |
| --- | --- | --- | --- | --- |
| `session_shell` | 内核 | 场景启动、契约自检、主物理步进、模式切换与输入路由 | `session_controller.gd`, `input_router.gd` | world_controllers |
| `world_controllers` | 树枝 | 移动滑翔、攀爬、载具、交互、展厅、外观目录、持枪骨架与生态/连招拆分模块 | `locomotion_controller.gd`, `climb_controller.gd`, `vehicle_controller.gd`, `interact_controller.gd`, `showroom_controller.gd`, `avatar_tactical_rig.gd`, `tactical_posture_controller.gd`, `cosmetic_catalog.gd`, `avatar_combat_poses.gd`, `ecology_biome_builder.gd`, `qa_live_world_slice.gd` | （不依赖任何模块） |

## 3. 动词：系统怎么变

### K4 状态与迁移

**`WorldMode`**（`WorldSession.mode_state`）：IDLE（待机）；RUN（奔跑）；SPRINT（冲刺）；AIR（滞空）；GLIDE（滑翔）；SWIM（游泳）；CLIMB（攀爬）；DRIVE（驾驶）；COMBAT（战斗）；STAGGER（硬直）。初始 IDLE；终止 —。状态只能在 `session_controller.gd`, `input_router.gd` 里写入；其余迁移一律非法。锚点 `session_controller.gd::dispatch_mode_event`

| 迁移 | 由动作 | 谁能触发 | 前置规则 |
| --- | --- | --- | --- |
| IDLE → SWIM | `dispatch_hero_mode` | player | — |
| SWIM → CLIMB | `dispatch_hero_mode` | player | — |
| CLIMB → DRIVE | `dispatch_hero_mode` | player | — |
| DRIVE → RUN | `dispatch_hero_mode` | player | — |
| RUN → SPRINT | `dispatch_hero_mode` | player | — |
| SPRINT → AIR | `dispatch_hero_mode` | player | — |
| AIR → GLIDE | `dispatch_hero_mode` | player | — |
| GLIDE → COMBAT | `dispatch_hero_mode` | player | — |
| COMBAT → STAGGER | `dispatch_hero_mode` | player | — |
| STAGGER → IDLE | `dispatch_hero_mode` | player | — |

### 动作

| 动作 | 做什么 | 作用于 | 效果 | 前置 | 调用 | 模块 | 锚点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `boot_session()` | 初始化世界节点、注册全部状态清理钩子并校验资产/反应矩阵 Schema | WorldSession | 创建 WorldSession；改 WorldSession.contracts_verified | I1 | engine_contracts | session_shell | `session_controller.gd::ready_boot` |
| `dispatch_hero_mode()` | 经 CoreModeStateController 派发姿态迁移并执行对应清理钩子 | WorldSession | WorldMode: IDLE→SWIM；WorldMode: SWIM→CLIMB；WorldMode: CLIMB→DRIVE；WorldMode: DRIVE→RUN；WorldMode: RUN→SPRINT；WorldMode: SPRINT→AIR；WorldMode: AIR→GLIDE；WorldMode: GLIDE→COMBAT；WorldMode: COMBAT→STAGGER；WorldMode: STAGGER→IDLE | — | engine_contracts | session_shell | `session_controller.gd::dispatch_mode_event` |
| `launch_cs_mode()` | 清理开放世界探索状态并路由进入 CS 5v5 爆破对局 | WorldSession | [路由] | — | cs_mode_service | session_shell | `input_router.gd::handle_input` |
| `apply_tactical_rig()` | 为展厅与吃鸡子系统提供统一 6-DOF 持枪装配与武器涂装 | TacticalRig | [只读] | — | — | world_controllers | `avatar_tactical_rig.gd::sync_br_weapon` |

### K5 规则

| 编号 | 类型 | 规则 | 约束 | 为什么 | 由什么强制 |
| --- | --- | --- | --- | --- | --- |
| I1 | 前置 | 主场景启动时 state_matrix、asset_manifest 与 reaction_matrix 必须全部通过校验且无未处理钩子 | WorldSession.contracts_verified | — | `session_controller.gd::init_mode_controller` |

### K6 权限与归属

| 角色 | 类型 | 是谁 | 能触发的动作 |
| --- | --- | --- | --- |
| `player` | human | 在风岛自由探索或切换竞技模式的玩家 | boot_session, dispatch_hero_mode, launch_cs_mode, apply_tactical_rig |

### K7 一致性与并发

| 动作 | 原子 | 幂等键 | 并发控制 |
| --- | --- | --- | --- |
| `boot_session` | 是 | natural | — |
| `dispatch_hero_mode` | 是 | natural | — |
| `launch_cs_mode` | 是 | natural | — |

### K8 失败语义

| 编号 | 动作 | 原因 | 系统行为 | 对象停在 | 用户看到 | 错误类型 |
| --- | --- | --- | --- | --- | --- | --- |
| F1 | boot_session | invalid（engine_contracts）（违反 I1） | fail | — | 记录 contracts_verified=false 并输出启动契约校验警告 | `session_controller.gd::init_mode_controller` |
| F2 | launch_cs_mode | unavailable（cs_mode_service） | fail | — | CS 模式未挂载时安全停留在当前场景不崩退 | `input_router.gd::handle_input` |
| F3 | dispatch_hero_mode | invalid（engine_contracts） | fail | — | 状态控制器未就绪时返回空迁移字典，不触发未定义状态异常 | `session_controller.gd::dispatch_mode_event` |

## 4. 承诺：对外承诺了什么（不可逆）

### K9 对外契约

| 契约 | 形式 | 暴露 | 唯一来源 | 兼容策略 | 谁在依赖 |
| --- | --- | --- | --- | --- | --- |
| `tactical_rig_api` | lib | apply_tactical_rig | `avatar_tactical_rig.gd` | 只增不改 | battle_royale |
| `world_entry_api` | lib | boot_session, dispatch_hero_mode, launch_cs_mode | `session_controller.gd` | 只增不改 | game.gd |

### K10 外部依赖

| 依赖 | 用途 | 我们的假设 | 端口（只许在这里用） | 包 | 失效时 | 可替换 |
| --- | --- | --- | --- | --- | --- | --- |
| `engine_contracts` | 调用 engine_core 状态控制器与 JSON Schema 校验 | — | `session_controller.gd` | — | F1, F3 | 困难 |
| `cs_mode_service` | 经 cs_defusal 契约启动与切换 5v5 爆破对局 | — | `session_controller.gd`, `input_router.gd` | — | F2 | 容易 |

### K11 数据生命周期

已定

### K12 质量约束

| 编号 | 指标 | 阈值 | 约束谁 | 怎么测 |
| --- | --- | --- | --- | --- |
| N1 | 单脚本 LOC 与实机帧率 | <= 1200 LOC 且 >= 60 FPS | session_shell, world_controllers | `qa_live_world_slice.gd` |

## 5. 证据：怎么知道它是对的

### K13 验收例子（测试在 `tests/acceptance/`，测试名或注释里带编号）

**主场景用例**

- **E1** [S1] 给定启动主场景 main.tscn，当 `boot_session`，则初始化世界、角色与 HUD，contracts_verified=true。（验证 I1）
- **E2** [S1] 给定主角处于瞄准状态并触发 enter_water 事件，当 `dispatch_hero_mode`，则迁移至 SWIM 并执行 cancel_aim/holster_weapon，0 未处理钩子。（WorldMode.IDLE → WorldMode.SWIM）
- **E3** [S1] 给定玩家在主界面触发进入 CS 5v5，当 `launch_cs_mode`，则干净清理探索状态并启动 CS 5v5 对局。

**边缘与异常用例**

- **E4** 给定展厅或吃鸡切换至 AKM-47 实体模型，当 `apply_tactical_rig`，则依 6-DOF Socket 挂载武器并应用选中涂装。
- **E5** 给定启动期某份数据契约表损坏或缺失字段，当 `boot_session`，则触发 F1 记录告警而不静默吞错。（验证 I1 · 演示 F1）

## 6. 肉体（可以整块重新生成）

只要满足以上各节，下面这些模块的内部实现由 AI 决定；验收看行为，不审实现：`world_controllers`（locomotion_controller.gd, climb_controller.gd, vehicle_controller.gd, interact_controller.gd, showroom_controller.gd, avatar_tactical_rig.gd, tactical_posture_controller.gd, cosmetic_catalog.gd, avatar_combat_poses.gd, ecology_biome_builder.gd, qa_live_world_slice.gd）。

## 7. 与“平均项目”不同的决定

_（无）_

## 8. 决定

### 待决问题

_（无）_
