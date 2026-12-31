# 系统地图：skywake

> **由 `kernel.yaml` 生成（内核元模型 v2 · 系统地图），不要手改。** 改地图就改 `kernel.yaml`，再运行 `python3 .kernel-map/bin/kernel_model.py render --write`。
> **单机/局域网 3D 战术动作游戏《风屿行者 · Skywake》的多系统内核地图，按单向依赖划分引擎底座、CS 5v5 爆破、苍穹大逃杀、开放世界主壳与离线资产质检工厂。**
> **刻意不做：** 禁止 engine_core 反向依赖任何 games/* 子系统或根目录业务符号；禁止跨系统绕过契约与 exports 直接耦合内部实现；禁止运行时硬编码武器/载具魔法坐标（统一走 6-DOF Socket_* 契约）；禁止 PLACEHOLDER 灰盒进入 Gate 4 或单运行时脚本超 1200 LOC；不建设云端账号、公网撮合服或商业内购
> **怎么读：** 先读这一页，再读你要改的那个系统目录里的 KERNEL.md；系统之间只经下面的契约来往，不直接引用对方的代码（exports 除外）。

## 1. 系统

| 系统 | 管什么 | 目录 | 负责 | exports | 元素 | 错误 | 缺口 | 提示 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `engine_core` | Layer 1 可复用引擎底座：6-DOF Socket/IK、状态打断矩阵、Schema 校验、8 点接地与战术规则核 | `core/` | Core Architect | `core/contracts/`、`core/tactical/`、`core/ik/`、`core/world/`、`core/character/` | 39 | 0 | 0 | 1 |
| `cs_defusal` | CS 5v5 经典爆破子系统（Dust2/Mirage/Inferno/Skyport）、Bot 战术 AI、实体丢枪与电竞 HUD | `games/cs_defusal/` | Tactical Mode Team | `games/cs_defusal/cs_defusal.gd`、`games/cs_defusal/cs_state.gd` | 25 | 0 | 0 | 0 |
| `battle_royale` | 苍穹大逃杀子系统：跳伞空降、三级防具背包、5 类战术炸弹与吃鸡战斗表现 | `games/battle_royale/` | Royale Mode Team | `games/battle_royale/royale_combat.gd` | 22 | 0 | 0 | 0 |
| `open_world` | 风岛开放世界主壳控制器群（会话/移动/输入/载具/攀爬/交互/展厅与生态/角色动作模块） | `games/skywake/` | World Systems Team | `games/skywake/avatar_tactical_rig.gd`、`games/skywake/tactical_posture_controller.gd`、`games/skywake/cosmetic_catalog.gd` | 25 | 0 | 0 | 0 |
| `asset_factory` | Layer 2 Blender 5.2 无头建模、6-DOF Socket 注入与 Golden Baseline 视觉回归工厂 | `pipeline/` | Art Pipeline Team | `pipeline/qa/` | 19 | 0 | 0 | 0 |

## 2. 系统之间

实线：同步调用（调用方 → 提供方，标契约）；虚线：事件（发出方 → 订阅方）。

```mermaid
flowchart LR
  n0["engine_core"]
  n1["cs_defusal"]
  n2["battle_royale"]
  n3["open_world"]
  n4["asset_factory"]
  n1 -->|"tactical_rules_api"| n0
  n1 -->|"contracts_ik_api"| n0
  n2 -->|"tactical_rules_api"| n0
  n2 -->|"tactical_rig_api"| n3
  n3 -->|"contracts_ik_api"| n0
  n3 -->|"cs_match_api"| n1
  n4 -->|"contracts_ik_api"| n0
```

## 3. 跨系统的契约

| 提供方 | 契约 | 形式 | 兼容 | 使用方 |
| --- | --- | --- | --- | --- |
| `engine_core` | `tactical_rules_api` | lib | additive | cs_defusal（调用）、battle_royale（调用） |
| `engine_core` | `contracts_ik_api` | lib | additive | cs_defusal（调用）、open_world（调用）、asset_factory（调用） |
| `open_world` | `tactical_rig_api` | lib | additive | battle_royale（调用） |
| `cs_defusal` | `cs_match_api` | lib | additive | open_world（调用） |

## 4. 地图的发现

_（无）_

## 5. 决定

### 待决问题

_（无）_

### 已做的决定

| 编号 | 问题 | 选择 | 理由 | 影响 | 日期 |
| --- | --- | --- | --- | --- | --- |
| Q1 | 仓库 4 大玩法（CS 5v5 / 吃鸡 / 开放世界 / 局域网联机）是维持单内核，还是拆为多系统内核地图？ | B：拆分为多系统内核地图（systems: engine_core / cs_defusal / battle_royale / open_world / asset_factory） | 用户拍板拆分多系统内核地图，将 53k LOC 按物理目录与契约边界拆为 5 个各自可读、严格无环的子系统 | engine_core, cs_defusal, battle_royale, open_world, asset_factory | 2026-12-31 |
| Q2 | 开放世界角色姿态切换是否彻底收口到 CoreModeStateController？ | A：主路径接通 CoreModeStateController 驱动清理钩子，渐进淘汰裸布尔 | 状态矩阵接管运行时才能根治交叉切换卡死 | engine_core, open_world | 2026-12-31 |
| Q5 | 经典三图（Dust2 / Mirage / Inferno）实机 Draw Calls（1150–3800，120 FPS）是否调整宪章预算，还是编写静态合批压回 900？ | A：宪章按 M1 Pro Metal 4 实测调整经典建筑图预算为 <= 4000 draws 且死守 >= 60 FPS（de_skyport 保持 <= 900） | 用户拍板采纳 Q5-A，三张经典图实机已稳跑 118–121 FPS，优先保真与可维护性 | cs_defusal | 2026-12-31 |

## 6. 变更记录

| 日期 | 改了什么 | 为什么 | 受影响 |
| --- | --- | --- | --- |
| 2026-12-31 | 依用户裁决（Q1=B、Q5=A）升级为 5 子系统无环内核地图，并将 CS 5v5 与吃鸡物理拆入 games/cs_defusal 与 games/battle_royale | 消除单仓单内核认知过载，确立跨子系统单向契约边界并锁定 Q5-A 性能预算 | engine_core, cs_defusal, battle_royale, open_world, asset_factory |
