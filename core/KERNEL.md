# 系统内核：engine_core

> **由 `kernel.yaml` 生成（内核元模型 v2），不要手改。** 改内核就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **状态：** 已确认 · 2026-12-31 · 元素 39 · 待决问题 0 · 未经人确认 0
> **给 AI：** 紧凑版：每一行都是硬约束，用编号引用；肉体可自由实现，其余只能提议修改；代码要和锚点配对。

## 0. 维度

| 维度 | 状态 | | 维度 | 状态 |
| --- | --- | --- | --- | --- |
| K1 术语 | 已定 | | K8 失败语义 | 已定 |
| K2 实体与数据 | 已定 | | K9 对外契约 | 已定 |
| K3 边界 | 已定 | | K10 外部依赖 | 不适用：纯内存规则与引擎数学底座，不调用外部网络、磁盘或第三方服务 |
| K4 状态与迁移 | 已定 | | K11 数据生命周期 | 已定 |
| K5 不变量 | 已定 | | K12 质量约束 | 已定 |
| K6 权限与归属 | 已定 | | K13 验收例子 | 已定 |
| K7 一致性与并发 | 已定 | |  |  |

## 1. 系统做什么

零游戏专属依赖的 3D 动作与战术规则引擎底座，提供 6-DOF Socket/IK、状态打断控制器、Schema 校验、8 点坡面接地与 CS/吃鸡纯数学规则核。

**刻意不做（边界）：** 禁止 preload、load 或引用任何 games/*、data/* 硬编码路径或 Skywake 业务符号；不直接持有 HUD、音效或渲染特效表现实现

### 核心场景（用户旅程）

- **S1 爆破规则核状态机推演**（caller_game）：`start_round` → `step_plant` → `step_defuse` → `cancel_bomb_action` → `tick_round` ⇒ 状态迁移与 cs_state_matrix.json 严格 1-to-1 对齐，经济与比分确定性结算
- **S2 数据驱动姿态迁移与 6-DOF 校验**（caller_game）：`dispatch_mode` → `validate_sockets` → `validate_schemas` ⇒ 零未处理清理钩子，零占位资产或缺失 Socket 混入

## 2. 名词：系统是什么

### K1 术语

| 词 | 指 | 定义 | 不是 | 代码里不许叫 |
| --- | --- | --- | --- | --- |
| Socket6DOF | `contracts` | 写入 GLB 的 6 自由度空节点（位置+旋转基），用于零魔法坐标驱动二骨手臂 IK | — | — |

### K2 值类型

| 值类型 | 语义 | 说明 | 锚点 |
| --- | --- | --- | --- |
| `CSTeam` | enum（CT / T） | CT 反恐精英 / T 爆破小队 | `tactical/defusal_rules.gd::Team` |
| `AssetTier` | enum（PRODUCTION / PLACEHOLDER / PROCEDURAL_TRIM） | 3D 资产入库分级（Gate 4 禁 PLACEHOLDER） | `contracts/data_schemas.gd::ALLOWED_ASSET_TIERS` |
| `MaxUtilityCap` | int；**常量 = 4**；范围 1..6 | 单干员最多携带 4 颗投掷物 | `tactical/tactical_economy.gd::MAX_TOTAL_UTILITY` |
| `C4FuseDuration` | duration；**常量 = 40s**；范围 30s..50s | C4 安放激活至引爆总时长 | `tactical/defusal_rules.gd::C4_FUSE_DURATION` |

### K2 对象

| 对象 | 属性（键加粗） | 模块 | 持久化 | 锚点 |
| --- | --- | --- | --- | --- |
| `DefusalRules` | **round_num: int** [immutable] · phase: DefusalPhase · ct_score: int · t_score: int · player_team: CSTeam · bomb_planted: bool · bomb_site: string? | tactical | 否 | `tactical/defusal_rules.gd::CoreDefusalRules` |
| `ModeState` | **controller_id: string** [immutable] · current_state: string | rig_world | 否 | `character/mode_state_controller.gd::CoreModeStateController` |
| `AssetManifest` | **asset_id: string** [immutable] · tier: AssetTier | contracts | 否 | `contracts/data_schemas.gd::validate_asset_manifest` |

### K3 边界

| 模块 | 层 | 负责 | 路径 | 可以依赖（白名单） |
| --- | --- | --- | --- | --- |
| `contracts` | 内核 | 6-DOF Socket、状态矩阵、JSON Schema 与 3D 几何不变式 | `contracts/`, `qa/` | （不依赖任何模块） |
| `tactical` | 内核 | 爆破 8 态状态机、经济规则、弹道散布与吃鸡背包容量规则 | `tactical/` | （不依赖任何模块） |
| `rig_world` | 内核 | 6-DOF 手臂 IK、8 点坡面接地与数据驱动状态控制器 | `ik/`, `world/`, `character/` | contracts |

## 3. 动词：系统怎么变

### K4 状态与迁移

**`DefusalPhase`**（`DefusalRules.phase`）：FREEZE_BUY（冻结买枪）；LIVE（交火期）；PLANTING（安包读条）；BOMB_PLANTED（C4 40s 倒计时）；DEFUSING（拆包读条）；ROUND_END（回合结算）；HALFTIME（半场换边）；MATCH_OVER（完赛）。初始 FREEZE_BUY；终止 MATCH_OVER。状态只能在 `tactical/` 里写入；其余迁移一律非法。锚点 `tactical/defusal_rules.gd::Phase`

| 迁移 | 由动作 | 谁能触发 | 前置规则 |
| --- | --- | --- | --- |
| FREEZE_BUY → LIVE | `start_round` | caller_game | — |
| LIVE → PLANTING | `step_plant` | caller_game | — |
| PLANTING → BOMB_PLANTED | `step_plant` | caller_game | — |
| PLANTING → LIVE | `cancel_bomb_action` | caller_game | — |
| BOMB_PLANTED → DEFUSING | `step_defuse` | caller_game | — |
| DEFUSING → BOMB_PLANTED | `cancel_bomb_action` | caller_game | — |
| DEFUSING → ROUND_END | `step_defuse` | caller_game | — |
| LIVE → ROUND_END | `tick_round` | caller_game, sim_clock | — |
| BOMB_PLANTED → ROUND_END | `tick_round` | caller_game, sim_clock | — |
| ROUND_END → FREEZE_BUY | `start_round` | caller_game | — |
| ROUND_END → HALFTIME | `tick_round` | caller_game, sim_clock | — |
| HALFTIME → FREEZE_BUY | `start_round` | caller_game | — |
| ROUND_END → MATCH_OVER | `tick_round` | caller_game, sim_clock | — |

### 动作

| 动作 | 做什么 | 作用于 | 效果 | 前置 | 调用 | 模块 | 锚点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `start_round()` | 重置回合阶段、C4 状态与冻结计时 | DefusalRules | DefusalPhase: FREEZE_BUY→LIVE；DefusalPhase: ROUND_END→FREEZE_BUY；DefusalPhase: HALFTIME→FREEZE_BUY；创建 DefusalRules；改 DefusalRules.bomb_planted, DefusalRules.bomb_site | — | — | tactical | `tactical/defusal_rules.gd::start_round` |
| `step_plant()` | 推进 3.2s 安放读条并在完成帧激活 C4 与 40s 倒计时 | DefusalRules | DefusalPhase: LIVE→PLANTING；DefusalPhase: PLANTING→BOMB_PLANTED；改 DefusalRules.bomb_planted, DefusalRules.bomb_site | — | — | tactical | `tactical/defusal_rules.gd::step_plant` |
| `step_defuse()` | 推进 10s/5s 拆包读条并在完成帧判定 CT 获胜 | DefusalRules | DefusalPhase: BOMB_PLANTED→DEFUSING；DefusalPhase: DEFUSING→ROUND_END；改 DefusalRules.ct_score | — | — | tactical | `tactical/defusal_rules.gd::step_defuse` |
| `cancel_bomb_action()` | 打断 PLANTING/DEFUSING 读条并回退至前置阶段 | DefusalRules | DefusalPhase: PLANTING→LIVE；DefusalPhase: DEFUSING→BOMB_PLANTED | — | — | tactical | `tactical/defusal_rules.gd::cancel_bomb_action` |
| `tick_round()` | 步进 60Hz 计时并结算全灭、引爆、超时与半场/完赛 | DefusalRules | DefusalPhase: LIVE→ROUND_END；DefusalPhase: BOMB_PLANTED→ROUND_END；DefusalPhase: ROUND_END→HALFTIME；DefusalPhase: ROUND_END→MATCH_OVER；改 DefusalRules.ct_score, DefusalRules.t_score | — | — | tactical | `tactical/defusal_rules.gd::tick` |
| `dispatch_mode()` | 按 state_matrix.json 迁移姿态并执行全部清理钩子 | ModeState | 创建 ModeState；改 ModeState.current_state | — | — | rig_world | `character/mode_state_controller.gd::dispatch` |
| `validate_sockets()` | 检查节点树是否包含全部必需 Socket_* 空节点 | AssetManifest | [只读] | — | — | contracts | `contracts/socket_contract.gd::validate_required_sockets` |
| `validate_schemas()` | 校验资产清单、武器表、CS 武器目录与反应矩阵 Schema | AssetManifest | [只读] | I2 | — | contracts | `contracts/data_schemas.gd::validate_asset_manifest` |

### 自动触发

| 动作 | 什么时候 | 一致性 | 执行者 |
| --- | --- | --- | --- |
| `tick_round` | 进入 DefusalPhase.BOMB_PLANTED 满 C4FuseDuration（40s） | 定时、等待，或事后执行（最终一致） | caller_game, sim_clock |

### K5 规则

| 编号 | 类型 | 规则 | 约束 | 为什么 | 由什么强制 |
| --- | --- | --- | --- | --- | --- |
| I1 | 不变量 | 处于 BOMB_PLANTED 或 DEFUSING 时 bomb_site 非空 | 处于 BOMB_PLANTED、DEFUSING 时：bomb_site 有值；常量 C4FuseDuration, MaxUtilityCap | 防止无包点幽灵炸弹破坏雷达与回防 | `tactical/defusal_rules.gd::step_plant` |
| I2 | 前置 | 非开发态清单中不得包含 PLACEHOLDER 级别资产 | AssetManifest.tier | 阻断占位灰盒流入正式交付 | `contracts/data_schemas.gd::validate_asset_manifest` |

不变量由谁守住：改了它约束的数据的动作，都可能让它不成立。

| 不变量 | 可能破坏它的动作 | 怎么守住 |
| --- | --- | --- |
| I1 | start_round（写 DefusalRules.bomb_site）；step_plant（让 DefusalRules 进入 BOMB_PLANTED、写 DefusalRules.bomb_site；例子 E2） | 这些动作都要调用 `step_plant`（检查器核对）；进入 BOMB_PLANTED、DEFUSING 的动作要写 bomb_site（验证器、检查器核对） |

### K6 权限与归属

| 角色 | 类型 | 是谁 | 能触发的动作 |
| --- | --- | --- | --- |
| `caller_game` | external | 调用 engine_core 规则核与契约层的上层游戏子系统或自动化测试 | start_round, step_plant, step_defuse, cancel_bomb_action, tick_round, dispatch_mode, validate_sockets, validate_schemas |
| `sim_clock` | system | 推进 60Hz 定时倒计时触发的内部系统时钟角色 | tick_round |

### K7 一致性与并发

| 动作 | 原子 | 幂等键 | 并发控制 |
| --- | --- | --- | --- |
| `start_round` | 是 | natural | — |
| `step_plant` | 是 | natural | — |
| `step_defuse` | 是 | natural | — |
| `cancel_bomb_action` | 是 | natural | — |
| `tick_round` | 是 | natural | — |
| `dispatch_mode` | 是 | natural | — |

### K8 失败语义

| 编号 | 动作 | 原因 | 系统行为 | 对象停在 | 用户看到 | 错误类型 |
| --- | --- | --- | --- | --- | --- | --- |
| F1 | validate_schemas | rejected（违反 I2） | fail | — | 返回 ok=false 与违规 PLACEHOLDER 资产清单 | `contracts/data_schemas.gd::validate_asset_manifest` |

## 4. 承诺：对外承诺了什么（不可逆）

### K9 对外契约

| 契约 | 形式 | 暴露 | 唯一来源 | 兼容策略 | 谁在依赖 |
| --- | --- | --- | --- | --- | --- |
| `tactical_rules_api` | lib | start_round, step_plant, step_defuse, cancel_bomb_action, tick_round | `tactical/defusal_rules.gd` | 只增不改 | cs_defusal, battle_royale |
| `contracts_ik_api` | lib | dispatch_mode, validate_sockets, validate_schemas | `contracts/socket_contract.gd` | 只增不改 | cs_defusal, open_world, asset_factory |

### K10 外部依赖

不适用：纯内存规则与引擎数学底座，不调用外部网络、磁盘或第三方服务

### K11 数据生命周期

已定

### K12 质量约束

| 编号 | 指标 | 阈值 | 约束谁 | 怎么测 |
| --- | --- | --- | --- | --- |
| N1 | core/ 引用 games/ 或根目录脚本数量 | == 0 | contracts, tactical, rig_world | `qa/geometry_invariants.gd` |

## 5. 证据：怎么知道它是对的

### K13 验收例子（测试在 `tests/acceptance/`，测试名或注释里带编号）

**主场景用例**

- **E1** [S1] 给定新开爆破回合，当 `start_round`，则重置 C4 状态，冻结结束进入 LIVE。（结束于 DefusalPhase.LIVE）
- **E2** [S1] 给定T 在 A 点读条 3.2s 安放 C4，当 `step_plant`，则进入 PLANTING 并在满读条后激活 BOMB_PLANTED 与 bomb_site=A。（DefusalPhase.LIVE → DefusalPhase.PLANTING · 验证 I1）
- **E3** [S1] 给定CT 在拆包读条途中松手或完成拆包，当 `cancel_bomb_action`，则清零读条退回 BOMB_PLANTED；满读条由 step_defuse 进入 ROUND_END。（DefusalPhase.DEFUSING → DefusalPhase.BOMB_PLANTED）
- **E4** [S2] 给定上层派发 enter_water 事件，当 `dispatch_mode`，则迁移至 SWIM 并同步触发全部清理钩子。
- **E5** [S2] 给定资产清单含 PLACEHOLDER 资产且 allow_placeholders=false，当 `validate_schemas`，则返回 F1 拒绝通过。（验证 I2 · 演示 F1）

**边缘与异常用例**

- **E6** 给定C4 在 B 点被拆弹器满 5s 拆除，当 `step_defuse`，则CT 得分 +1 进入 ROUND_END。（DefusalPhase.DEFUSING → DefusalPhase.ROUND_END）
- **E7** 给定40s C4 倒计时耗尽，当 `tick_round`，则判定 T 获胜并进入 ROUND_END。（DefusalPhase.BOMB_PLANTED → DefusalPhase.ROUND_END）
- **E8** 给定校验武器 GLB 必需 Socket 集合，当 `validate_sockets`，则返回 ok=true 且缺失列表为空。
- **E9** 给定资产清单全部为 PRODUCTION/PROCEDURAL_TRIM 且字段完整，当 `validate_schemas`，则返回 ok=true 且 errors 为空。（验证 I2）

## 6. 肉体（可以整块重新生成）

只要满足以上各节，下面这些模块的内部实现由 AI 决定；验收看行为，不审实现：（无）。

## 7. 与“平均项目”不同的决定

_（无）_

## 8. 决定

### 待决问题

_（无）_
