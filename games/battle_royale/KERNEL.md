# 系统内核：battle_royale

> **由 `kernel.yaml` 生成（内核元模型 v2），不要手改。** 改内核就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **状态：** 已确认 · 2026-12-31 · 元素 22 · 待决问题 0 · 未经人确认 0
> **给 AI：** 紧凑版：每一行都是硬约束，用编号引用；肉体可自由实现，其余只能提议修改；代码要和锚点配对。

## 0. 维度

| 维度 | 状态 | | 维度 | 状态 |
| --- | --- | --- | --- | --- |
| K1 术语 | 已定 | | K8 失败语义 | 已定 |
| K2 实体与数据 | 已定 | | K9 对外契约 | 已定 |
| K3 边界 | 已定 | | K10 外部依赖 | 已定 |
| K4 状态与迁移 | 不适用：战局阶段推进由根壳 royale.gd 与毒圈时间表控制，子模块负责战斗、演员与补给 | | K11 数据生命周期 | 已定 |
| K5 不变量 | 已定 | | K12 质量约束 | 已定 |
| K6 权限与归属 | 已定 | | K13 验收例子 | 已定 |
| K7 一致性与并发 | 已定 | |  |  |

## 1. 系统做什么

提供 4.5km 海岛 30 人跳伞空降、三级头/甲/包、真实枪械光学镜换弹、5 类战术炸弹与 8 点贴地空投补给体验。

**刻意不做（边界）：** 禁止直接耦合 CS 5v5 爆破子系统（cs_defusal）；禁止使用纯色火柴人或未接地补给箱进入 Gate 4

### 核心场景（用户旅程）

- **S1 苍穹大逃杀空降与 5 类战术炸弹交火**（player）：`spawn_br_actors` → `fire_br_weapon` → `throw_br_bomb` ⇒ 角色持枪与对手全部 6-DOF 对齐，烟雾真遮挡 AI 视线，空投严密贴地

## 2. 名词：系统是什么

### K1 术语

_（无）_

### K2 值类型

| 值类型 | 语义 | 说明 | 锚点 |
| --- | --- | --- | --- |
| `BombKind` | enum（frag / smoke / flash / molotov / c4） | 手雷、遮挡烟雾弹、闪光弹、莫洛托夫燃烧瓶与遥控 C4 | `royale_combat.gd::throw_bomb_kind` |

### K2 对象

| 对象 | 属性（键加粗） | 模块 | 持久化 | 锚点 |
| --- | --- | --- | --- | --- |
| `BRLoadoutState` | **loadout_id: string** [immutable] · active_weapon: string · active_bomb: BombKind · smoke_active: bool | royale_combat | 否 | `royale_combat.gd::RoyaleCombat` |

### K3 边界

| 模块 | 层 | 负责 | 路径 | 可以依赖（白名单） |
| --- | --- | --- | --- | --- |
| `royale_combat` | 内核 | 8 枪弹道换弹、红点/4x/8x 镜、抛物线轨迹与 5 大战术炸弹 | `royale_combat.gd` | royale_loot |
| `royale_loot` | 树枝 | 8 点贴地空投箱、精英物资、体积烟雾与弹道冲击特效 | `royale_loot_fx.gd` | （不依赖任何模块） |
| `royale_presentation` | 树枝 | 运载舰翼伞跳伞演员、6-DOF 持枪对手与吃鸡背包 HUD | `royale_actors.gd`, `royale_inventory_hud.gd`, `qa_royale_slice.gd` | royale_combat, royale_loot |

## 3. 动词：系统怎么变

### K4 状态与迁移

不适用：战局阶段推进由根壳 royale.gd 与毒圈时间表控制，子模块负责战斗、演员与补给

### 动作

| 动作 | 做什么 | 作用于 | 效果 | 前置 | 调用 | 模块 | 锚点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `spawn_br_actors()` | 生成骨骼翼伞对手并按 8 点贴地规则放置空投补给箱 | BRLoadoutState | 创建 BRLoadoutState | — | — | royale_presentation | `royale_actors.gd::spawn_dropship_and_rivals` |
| `fire_br_weapon()` | 调用战术规则核与统一持枪骨架执行真弹匣射击与换弹 | BRLoadoutState | [编排] | — | engine_tactical, open_world_rig | royale_combat | `royale_combat.gd::tick_combat` |
| `throw_br_bomb()` | 依抛物线轨迹投掷高爆/烟雾/闪光/燃烧瓶或贴附遥控 C4 | BRLoadoutState | 改 BRLoadoutState.active_bomb, BRLoadoutState.smoke_active | I1 | engine_tactical | royale_combat | `royale_combat.gd::throw_bomb_kind` |

### K5 规则

| 编号 | 类型 | 规则 | 约束 | 为什么 | 由什么强制 |
| --- | --- | --- | --- | --- | --- |
| I1 | 前置 | 仅当对应战术炸弹库存 > 0 时允许投掷并扣减 | BRLoadoutState.active_bomb | — | `royale_combat.gd::throw_bomb_kind` |

### K6 权限与归属

| 角色 | 类型 | 是谁 | 能触发的动作 |
| --- | --- | --- | --- |
| `player` | human | 参与 30 人空降生存战的玩家 | spawn_br_actors, fire_br_weapon, throw_br_bomb |

### K7 一致性与并发

| 动作 | 原子 | 幂等键 | 并发控制 |
| --- | --- | --- | --- |
| `spawn_br_actors` | 是 | natural | — |
| `fire_br_weapon` | 是 | none | — |
| `throw_br_bomb` | 是 | natural | — |

### K8 失败语义

| 编号 | 动作 | 原因 | 系统行为 | 对象停在 | 用户看到 | 错误类型 |
| --- | --- | --- | --- | --- | --- | --- |
| F1 | throw_br_bomb | rejected（engine_tactical）（违反 I1） | fail | — | 库存不足时拒绝投掷且不生成爆炸/烟雾实体 | `royale_combat.gd::throw_bomb_kind` |
| F2 | fire_br_weapon | invalid（open_world_rig） | fail | — | 缺枪械资产或空弹匣时安全跳过射击不产生悬空模型 | `royale_combat.gd::tick_combat` |
| F3 | fire_br_weapon | invalid（engine_tactical） | fail | — | 弹道/背包规则核不可用或弹匣为空时中止开火并提示换弹 | `royale_combat.gd::tick_combat` |

## 4. 承诺：对外承诺了什么（不可逆）

### K9 对外契约

| 契约 | 形式 | 暴露 | 唯一来源 | 兼容策略 | 谁在依赖 |
| --- | --- | --- | --- | --- | --- |
| `br_combat_api` | lib | spawn_br_actors, fire_br_weapon, throw_br_bomb | `royale_combat.gd` | 只增不改 | open_world |

### K10 外部依赖

| 依赖 | 用途 | 我们的假设 | 端口（只许在这里用） | 包 | 失效时 | 可替换 |
| --- | --- | --- | --- | --- | --- | --- |
| `engine_tactical` | 调用 engine_core 背包容量、护甲减伤与烟雾遮挡数学 | — | `royale_combat.gd` | — | F1, F3 | 困难 |
| `open_world_rig` | 复用 open_world 导出的 6-DOF 第三人称枪械装配器 | — | `royale_combat.gd` | — | F2 | 容易 |

### K11 数据生命周期

已定

### K12 质量约束

| 编号 | 指标 | 阈值 | 约束谁 | 怎么测 |
| --- | --- | --- | --- | --- |
| N1 | Metal 4 实机帧率与空投 8 点贴地零浮空 | >= 60 FPS，补给箱与对手脚底零浮空 | royale_combat, royale_loot, royale_presentation | `qa_royale_slice.gd` |

## 5. 证据：怎么知道它是对的

### K13 验收例子（测试在 `tests/acceptance/`，测试名或注释里带编号）

**主场景用例**

- **E1** [S1] 给定战局开始生成运载舰与 30 名跳伞对手，当 `spawn_br_actors`，则全部对手使用骨骼翼伞与 6-DOF 武器，补给箱 8 点贴地。
- **E2** [S1] 给定玩家携带烟雾弹并按投掷键，当 `throw_br_bomb`，则生成真实遮挡 AI 视线的体积烟雾并扣减库存。（验证 I1）
- **E3** [S1] 给定玩家炸弹库存为 0 时尝试投掷，当 `throw_br_bomb`，则返回 F1 拒绝投掷。（验证 I1 · 演示 F1）

**边缘与异常用例**

- **E4** 给定玩家装备 M416 或 AWM 开火与换弹，当 `fire_br_weapon`，则按真弹匣消耗并经 6-DOF 骨架持枪表现。

## 6. 肉体（可以整块重新生成）

只要满足以上各节，下面这些模块的内部实现由 AI 决定；验收看行为，不审实现：`royale_loot`（royale_loot_fx.gd）、`royale_presentation`（royale_actors.gd, royale_inventory_hud.gd, qa_royale_slice.gd）。

## 7. 与“平均项目”不同的决定

_（无）_

## 8. 决定

### 待决问题

_（无）_
