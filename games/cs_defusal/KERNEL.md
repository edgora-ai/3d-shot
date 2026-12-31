# 系统内核：cs_defusal

> **由 `kernel.yaml` 生成（内核元模型 v2），不要手改。** 改内核就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **状态：** 已确认 · 2026-12-31 · 元素 25 · 待决问题 0 · 未经人确认 0
> **给 AI：** 紧凑版：每一行都是硬约束，用编号引用；肉体可自由实现，其余只能提议修改；代码要和锚点配对。

## 0. 维度

| 维度 | 状态 | | 维度 | 状态 |
| --- | --- | --- | --- | --- |
| K1 术语 | 已定 | | K8 失败语义 | 已定 |
| K2 实体与数据 | 已定 | | K9 对外契约 | 已定 |
| K3 边界 | 已定 | | K10 外部依赖 | 已定 |
| K4 状态与迁移 | 不适用：8 态回合状态机由 engine_core.tactical_rules_api 拥有并驱动 | | K11 数据生命周期 | 已定 |
| K5 不变量 | 已定 | | K12 质量约束 | 已定 |
| K6 权限与归属 | 已定 | | K13 验收例子 | 已定 |
| K7 一致性与并发 | 已定 | |  |  |

## 1. 系统做什么

提供四张经典与原创地图（Dust2/Mirage/Inferno/Skyport）的 5v5 第一人称爆破对局，零循环依赖编排购枪、枪械手感、Bot 战术 AI、实体丢枪与电竞 HUD。

**刻意不做（边界）：** 禁止子模块反向依赖 CSDefusal 编排器（统一经 CSMatchState 共享状态基类）；禁止 CSDrops 反向调用 CSBotAI（通过事件列表由编排器派发）；禁止 CSMapBuilder 反向引用 CSClassicMaps

### 核心场景（用户旅程）

- **S1 5v5 经典爆破对局与四图切换**（player）：`cs_start_match` → `cs_buy_item` → `cs_fire_shot` → `cs_drop_item` ⇒ 对局流畅运行于 60–120 FPS 且 6-DOF 握持误差 <= 25mm

## 2. 名词：系统是什么

### K1 术语

_（无）_

### K2 值类型

| 值类型 | 语义 | 说明 | 锚点 |
| --- | --- | --- | --- |
| `EloRating` | int；单位 ELO；范围 100..4000 | CS 5v5 持久化段位 ELO 积分 | `cs_match_meta.gd::rank_for_elo` |

### K2 对象

| 对象 | 属性（键加粗） | 模块 | 持久化 | 锚点 |
| --- | --- | --- | --- | --- |
| `CSMatchSession` | **current_map_id: string** [immutable] · active: bool · active_weapon_id: string · player_alive: bool · player_elo_delta: EloRating | cs_state_base | 否 | `cs_state.gd::CSMatchState` |

### K3 边界

| 模块 | 层 | 负责 | 路径 | 可以依赖（白名单） |
| --- | --- | --- | --- | --- |
| `cs_state_base` | 内核 | 承载对局共享字段、目录加载与编排器虚接口（破除循环依赖底座） | `cs_state.gd` | （不依赖任何模块） |
| `cs_maps` | 树枝 | 共享建材套件、Skyport 与 Dust2/Mirage/Inferno 地图派发与 AABB 碰撞 | `cs_map_kit.gd`, `cs_map_builder.gd`, `cs_classic_maps.gd`, `cs_map_dust2.gd`, `cs_map_mirage.gd`, `cs_map_inferno.gd` | （不依赖任何模块） |
| `cs_gameplay` | 树枝 | 射击弹道、实体丢枪、Bot 战术 AI、第一人称持枪模型与电竞 HUD | `cs_defusal.gd`, `cs_combat.gd`, `cs_drops.gd`, `cs_bot_ai.gd`, `cs_viewmodel.gd`, `cs_hud_layer.gd`, `cs_hud_art.gd`, `cs_input.gd`, `cs_match_meta.gd`, `cs_fx_helper.gd`, `qa_cs_defusal_slice.gd` | cs_state_base, cs_maps |

## 3. 动词：系统怎么变

### K4 状态与迁移

不适用：8 态回合状态机由 engine_core.tactical_rules_api 拥有并驱动

### 动作

| 动作 | 做什么 | 作用于 | 效果 | 前置 | 调用 | 模块 | 锚点 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `cs_start_match()` | 构建选定地图、生成 9 名战术 Bot 并初始化第一人称视角 | CSMatchSession | 创建 CSMatchSession；改 CSMatchSession.active, CSMatchSession.player_alive | — | engine_tactical, engine_contracts | cs_gameplay | `cs_defusal.gd::start` |
| `cs_buy_item()` | 调用经济规则核校验购买区与阵营后配备武器与护甲道具 | CSMatchSession | 改 CSMatchSession.active_weapon_id | I1 | engine_tactical | cs_gameplay | `cs_defusal.gd::buy` |
| `cs_fire_shot()` | 依武器弹道曲线、移动散布与 AABB 穿墙厚穿计算命中伤害 | CSMatchSession | [编排] | — | engine_tactical | cs_gameplay | `cs_combat.gd::fire_player_bullet` |
| `cs_drop_item()` | 按 G 抛掷武器/C4 并在 3D 地面碰撞与 Bot 拾取事件中流转 | CSMatchSession | 改 CSMatchSession.active_weapon_id | — | — | cs_gameplay | `cs_drops.gd::drop_player_active` |

### K5 规则

| 编号 | 类型 | 规则 | 约束 | 为什么 | 由什么强制 |
| --- | --- | --- | --- | --- | --- |
| I1 | 前置 | 仅限冻结期或前 20s 出生点购买区内购枪，阵营专属武器不可跨阵营购买 | CSMatchSession.active_weapon_id | — | `cs_defusal.gd::buy` |

### K6 权限与归属

| 角色 | 类型 | 是谁 | 能触发的动作 |
| --- | --- | --- | --- |
| `player` | human | 第一人称参与 5v5 经典爆破对局的玩家 | cs_start_match, cs_buy_item, cs_fire_shot, cs_drop_item |

### K7 一致性与并发

| 动作 | 原子 | 幂等键 | 并发控制 |
| --- | --- | --- | --- |
| `cs_start_match` | 是 | natural | — |
| `cs_buy_item` | 是 | natural | — |
| `cs_fire_shot` | 是 | none | — |
| `cs_drop_item` | 是 | natural | — |

### K8 失败语义

| 编号 | 动作 | 原因 | 系统行为 | 对象停在 | 用户看到 | 错误类型 |
| --- | --- | --- | --- | --- | --- | --- |
| F1 | cs_buy_item | rejected（engine_tactical）（违反 I1） | fail | — | 提示“余额不足 / 非购买区 / 阵营受限”，资金与当前武器不变 | `cs_defusal.gd::buy` |
| F2 | cs_start_match | invalid（engine_contracts） | fail | — | 输出武器目录 Schema 校验告警并回退默认手枪配置 | `cs_state.gd::_ensure_catalog` |
| F3 | cs_fire_shot, cs_start_match | invalid（engine_tactical） | fail | — | 规则核不可用、冻结期或空弹匣时拒绝击发并安全回退 | `cs_combat.gd::fire_player_bullet` |

## 4. 承诺：对外承诺了什么（不可逆）

### K9 对外契约

| 契约 | 形式 | 暴露 | 唯一来源 | 兼容策略 | 谁在依赖 |
| --- | --- | --- | --- | --- | --- |
| `cs_match_api` | lib | cs_start_match, cs_buy_item, cs_fire_shot, cs_drop_item | `cs_defusal.gd` | 只增不改 | open_world |

### K10 外部依赖

| 依赖 | 用途 | 我们的假设 | 端口（只许在这里用） | 包 | 失效时 | 可替换 |
| --- | --- | --- | --- | --- | --- | --- |
| `engine_tactical` | 调用 engine_core 爆破状态机、经济与弹道数学 | — | `cs_defusal.gd`, `cs_combat.gd` | — | F1, F3 | 困难 |
| `engine_contracts` | 调用 engine_core 校验武器目录 Schema 与 6-DOF 手部握持 IK | — | `cs_state.gd`, `cs_viewmodel.gd` | — | F2 | 困难 |

### K11 数据生命周期

已定

### K12 质量约束

| 编号 | 指标 | 阈值 | 约束谁 | 怎么测 |
| --- | --- | --- | --- | --- |
| N1 | Metal 4 实机帧率与 Draw Calls | >= 60 FPS（实测 118-121 FPS）；de_skyport <= 900 draws，经典建筑三图 <= 4000 draws | cs_maps, cs_gameplay | `qa_cs_defusal_slice.gd` |
| N2 | 主手/副手至 Socket_Grip 欧氏距离 | <= 25 mm | cs_gameplay | `qa_cs_defusal_slice.gd` |

## 5. 证据：怎么知道它是对的

### K13 验收例子（测试在 `tests/acceptance/`，测试名或注释里带编号）

**主场景用例**

- **E1** [S1] 给定玩家选择 de_dust2 并以 CT 开局，当 `cs_start_match`，则构建 Dust2 场景并生成 9 名 6-DOF 持枪 Bot。
- **E2** [S1] 给定CT 在购买区持 $5400 购买 M4A1-S 与拆弹器，当 `cs_buy_item`，则扣款准确并切换至新购武器。（验证 I1）
- **E3** [S1] 给定T 在购买区尝试购买 CT 拆弹器，当 `cs_buy_item`，则拒绝购买返回 F1。（验证 I1 · 演示 F1）
- **E4** [S1] 给定玩家手持步枪开火或按 G 丢弃主武器，当 `cs_drop_item`，则武器以抛物线落地并支持 E 拾取与 Bot 拾取事件返回。

**边缘与异常用例**

- **E5** 给定玩家急停开火命中目标或穿透木门，当 `cs_fire_shot`，则按全弹匣扫射曲线与厚穿规则结算部位伤害。

## 6. 肉体（可以整块重新生成）

只要满足以上各节，下面这些模块的内部实现由 AI 决定；验收看行为，不审实现：`cs_maps`（cs_map_kit.gd, cs_map_builder.gd, cs_classic_maps.gd, cs_map_dust2.gd, cs_map_mirage.gd, cs_map_inferno.gd）、`cs_gameplay`（cs_defusal.gd, cs_combat.gd, cs_drops.gd, cs_bot_ai.gd, cs_viewmodel.gd, cs_hud_layer.gd, cs_hud_art.gd, cs_input.gd, cs_match_meta.gd, cs_fx_helper.gd, qa_cs_defusal_slice.gd）。

## 7. 与“平均项目”不同的决定

_（无）_

## 8. 决定

### 待决问题

_（无）_
