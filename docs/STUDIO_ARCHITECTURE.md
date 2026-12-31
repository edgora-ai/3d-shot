# 工业化 3D 游戏三层系统架构与资产制造流水线规范

> **设计原则**：参考成熟 3D 游戏公司架构（Unreal Lyra / Rockstar RAGE / Nintendo EPD），彻底终结“3.5 万行大泥球 + 肉眼猜数字 + 施工者自审”的作坊式开发。
> **核心铁律**：① 引擎底座与游戏内容**单向依赖**；② 美术资产与代码通过 **6-DOF Socket + JSON 数据契约**解耦；③ 任何改动先过 **数学几何红线 + 单对象摄影棚**，再由**独立盲审 QA** 一票否决。

---

## 一、支柱 1：三层单向依赖系统架构（稳住可复用核心引擎）

```mermaid
flowchart TB
    subgraph L3["Layer 3 · 游戏定制内容层 (games/skywake/ + data/skywake/)"]
        G_DATA["纯数据配置<br/>slice_charter.yaml / weapons.json / vehicles.json / reactions.json"]
        G_CONTENT["Skywake 专属玩法与内容<br/>剧情 / 任务 / 通缉 / 神庙 / 城建 / 生态 / 吃鸡 / 室内"]
    end

    subgraph L2["Layer 2 · 数据、资产与质检工厂 (pipeline/ + ~/.agents/skills/game-*)"]
        P_BLENDER["Blender 5.2 无头加工<br/>朝向-Z / 单位米 / 原点落地 / 6-DOF Socket 注入"]
        P_INTAKE["Gate 1: asset_intake_check.py<br/>法线/UV/包络穿插/材质预算/Socket齐全"]
        P_LAB["Gate 2: 1秒单对象摄影棚 + 3D 几何不变式"]
        P_QA["Gate 4: QA 独占四视图/2×特写/8帧动作条 + 独立盲审一票否决"]
    end

    subgraph L1["Layer 1 · 可复用游戏核心底座 (core/) — 严禁反向引用 games/*"]
        C_CONTRACT["core/contracts/<br/>6-DOF Socket契约 · 状态打断矩阵 · 数据Schema"]
        C_IK["core/ik/<br/>统一二骨6-DOF解析IK（武器/弓/滑翔/攀爬/车/船共用）"]
        C_WORLD["core/world/<br/>8点坡面接地器 · 空间互斥放置 · 地形/天气/分批接口"]
        C_CHAR["core/character/ + core/camera/ + core/vehicle/ + core/ui/"]
        C_QA["core/qa/ + core/labs/<br/>3D几何物理不变式断言库 · 标准化摄影棚与QA固定机位"]
    end

    L3 -->|"只读接口 & 数据驱动"| L1
    L2 -->|"生产合格资产 & 门禁校验"| L3
    L2 -->|"调用不变式 & 摄影棚"| L1
```

### 强制依赖与体量红线
1. **单向依赖红线**：`core/` **严禁** `preload` 或引用任何 `games/` 下的脚本、剧情、地名或硬编码业务常量；换做任何另一款 3D 动作/开放世界游戏，`core/` + `pipeline/` 原样复用。
2. **模块体量红线**：所有新模块与拆分后模块严格 `<= 1,200 LOC`；单一职责，禁止把状态机、输入、渲染、任务剧情揉进同一文件。
3. **零魔法坐标红线**：手握武器、手扶方向盘、骑乘马镫、坐垫臀位等 **3D 接触关系全部由资产内的 6-DOF `Socket_*` 节点 + 角色端 `Char_*` 对偶节点驱动**，禁止在业务脚本硬编码 `Vector3(0.042, -0.068, 0.068)`。

### 现有 `3d-shot` 39 个脚本三层归属与绞杀者迁移图（Strangler Migration）

| 目标层 | 归属模块 | 现有对应脚本（及改造策略） |
| :--- | :--- | :--- |
| **Layer 1 · `core/contracts/`** | 6-DOF Socket、状态打断矩阵、数据 Schema | **新建**（`socket_contract.gd` / `state_matrix.gd` / `data_schemas.gd`） |
| **Layer 1 · `core/ik/`** | 统一 6-DOF 解析手臂/腿部 IK 与手指卷曲 | **新建** `socket_arm_ik.gd`，逐步替换 `windrunner.gd` / `vehicle.gd` / `boat.gd` 中 3 份重复 IK |
| **Layer 1 · `core/world/`** | 8 点坡面接地、道路/桥梁/地标互斥、地形/批处理 | **新建** `grounding_placer.gd`，逐步收编 `terrain.gd` / `art.gd` 及 `island.gd` 通用渲染内核 |
| **Layer 1 · `core/camera/` & `core/audio_vfx/` & `core/ui/`** | 通用多模式相机、音频池、特效池、分层 HUD 框架 | 收编 `camera_rig.gd` / `photo_mode.gd` / `sound.gd` / `effects.gd` / `progress.gd` / `locomotion.gd` / `runner_rig.gd` |
| **Layer 1 · `core/qa/` & `core/labs/`** | 3D 几何物理不变式断言 + 1 秒单对象摄影棚 | **新建** `geometry_invariants.gd` / `asset_pose_lab.gd` |
| **Layer 3 · `data/skywake/`** | 武器/载具/角色/状态矩阵/因果反应/切片宪章数据 | **新建** JSON/YAML 数据表，从 `avatar.gd` / `game.gd` / `vehicle.gd` / `island.gd` 剥离硬编码表 |
| **Layer 3 · `games/skywake/`** | Skywake 专属世界内容与玩法规则 | `story.gd` / `world_life.gd` / `chemistry.gd` / `encounters.gd` / `ecology.gd` / `royale.gd` / `interiors.gd` / `wanted.gd` / `events.gd` / `shrines.gd` / `metropolis.gd` / `survival.gd` / `missions.gd` / `arena.gd` / `resonance.gd` / `party.gd` / `duo.gd` / `expedition.gd`；将 `game.gd`(4485行) / `island.gd`(2523行) / `hud.gd`(2274行) 按职责拆薄为组合壳 |

---

## 二、支柱 2：数据、资产、流程与制造工厂

### 1. 数据驱动契约（Data Contracts）
所有玩法与资产参数外置到 `data/<game>/`，遵循统一 Schema：
- `slice_charter.yaml`：冻结本轮可玩切片范围、**刻意不做（Non-Goals）**、美术风格参考与性能预算。
- `asset_manifest.json`：登记每一个 `.glb` 的来源等级（`PRODUCTION` / `PLACEHOLDER` / `PROCEDURAL_TRIM`）、入库体检结果、所需 `Socket_*` 列表与 Look-Dev 材质组。
- `state_matrix.json`：显式定义 `状态 × 事件 → 目标状态 + 清理动作`（消灭卡死/状态残留）。
- `reaction_matrix.json`：显式定义 `玩家刺激 × 世界实体 → 物理/动画/音效/周边波纹`（保证“活的系统”）。
- `weapons.json` / `vehicles.json` / `mounts.json`：数值与 Socket 绑定配置，新增武器/载具无需改核心 IK 代码。

### 2. 6-DOF 对偶插槽标准（Asset ↔ Character Socket Standard）
- **世界坐标系约定**：前向 `-Z`、上方 `+Y`、右向 `+X`、单位 `1.0 = 1m`、静态地面资产底部中心对齐 `(0, 0, 0)`。
- **道具/载具端 `Socket_*` 空节点**（由 Blender 无头管线写入 `.glb`）：
  - 武器：`Socket_GripR`、`Socket_GripL`、`Socket_Muzzle`、`Socket_ArrowRest`、`Socket_StringNock`
  - 载具/船只：`Socket_SeatHips`、`Socket_WheelL`、`Socket_WheelR`、`Socket_EyeMin`、`Socket_HeadMax`
  - 坐骑：`Socket_Saddle`、`Socket_StirrupL`、`Socket_StirrupR`
- **角色端 `Char_*` 对偶标记**：`Char_PalmGripR`、`Char_PalmGripL`、`Char_FootSoleL`、`Char_FootSoleR`、`Char_EyePoint`、`Char_CrownTop`。
- **资产三档红线**：
  1. `PRODUCTION`（成品）：外部专业 3D 资产（Tripo / Meshy / PolyHaven / Sketchfab CC0 / Mixamo / Blender 手修），严禁代码手写三角面雕生物、角色、主力武器、英雄载具；
  2. `PLACEHOLDER`（灰盒占位）：仅允许在 `Gate 0.5` 手感验证期使用，Gate 4 见到任何 `PLACEHOLDER` 直接判 `REJECT`；
  3. `PROCEDURAL_TRIM`：仅限地形、着色器 VFX 与参数化建筑基座。

### 3. 角色与 Skill 家族拆分（1 总编排 + 5 专职角色 + 共享工具链）

| 角色 Skill | 定位 | 核心产出 / 门禁权力 |
| :--- | :--- | :--- |
| `game-studio` | 总流程编排器 | 3 级任务路由（L1 微调 / L2 单对象 / L3 完整切片）、Stage-Gate 推进、2 轮熔断升级、黄金基线锁 |
| `game-director-spec` | 系统制片与架构策划 | `slice_charter.yaml`、`Non-Goals`、`state_matrix.json`、`reaction_matrix.json`、模块契约 |
| `game-art-pipeline` | 美术管线与 TA | Blender 5.2 无头标准化、6-DOF `Socket_*` 注入、`asset_intake_check.py`、Look-Dev 风格统一转盘 |
| `game-feel-rigging` | 角色动作与手感工程师 | 1 秒级 `Asset & Pose Lab`、6-DOF Socket IK、8 帧动作连拍胶片条、相机与打击感 |
| `game-systems-world` | 世界与系统工程师 | Layer 1 通用底座开发、Layer 3 正交业务模块（`≤1200 LOC`）、8 点接地与互斥、60 FPS 预算 |
| `game-blind-qa` | 独立盲审质检官 | **最高一票否决权**：QA 独占固定多视角机位、自动 2× 接触区裁切、不看 diff/自述盲审，任一 S0/S1 直接 `REJECT` |
| `game-studio-tools` | 共享确定性工具脚本 | `asset_intake_check.py` / `blender_normalize_glb.py` / `qa_pack_evidence.py` / `game_audit.py` / `verify_loop.py` |

### 4. 五关门禁（Stage-Gate）与三个人类不可外包拍板点
- **Gate 0（切片冻结 — 人类拍板①）**：锁范围、视觉参考、状态/因果表与 Non-Goals。
- **Gate 0.5（灰盒手感 — 人类拍板②）**：纯灰盒 60 秒真机试玩，确认“移动/战斗/核心循环真的好玩”才进美术。
- **Gate 1（资产入库）**：Blender 标准化 + `asset_intake_check.py` 全绿 + Look-Dev 同框色板/材质统一。
- **Gate 2（1 秒单对象摄影棚）**：单对象加载 + `geometry_invariants.gd` 数学红线（手-插槽 `<20mm`、法线点积 `>0.80`、零穿模/挡脸）+ 四视图通过。
- **Gate 3（场景集成）**：编译全绿 + `game_audit.py` 0 error + 8 点接地/互斥不变式 + 无头回归 + 60 FPS 预算。
- **Gate 4（黑盒盲审 + 黄金基线锁 → 人类终审③）**：独立盲审 QA 仅凭固定机位原图 + 2× 局部裁切 + 8 帧动作条裁决 `PASS/REJECT`；连续 2 轮同缺陷打回自动**熔断升级**；通过后锁进 `qa/golden_baselines/` 防后续退化。

---

## 三、支柱 3：游戏定制层按架构落地的分阶段路线

1. **阶段 1（本次立即落地）**：
   - 搭建全套 `game-studio` + 5 专职角色 Skill + `game-studio-tools` 真实脚本（对接本机 Blender 5.2 / Godot 4.7 / ffmpeg）；
   - 在 `core/` 落地首批可复用底座（`socket_contract.gd`、`state_matrix.gd`、`data_schemas.gd`、`socket_arm_ik.gd`、`grounding_placer.gd`、`geometry_invariants.gd`、`asset_pose_lab.gd`）；
   - 用真实 GLB + Blender 无头 Socket 注入 + 1 秒摄影棚 + 独立盲审 QA 子 Agent 完整跑通 1 个端到端闭环，且现有 13 套回归 0 破坏。
2. **阶段 2（稳住核心引擎替换旧胶水）**：
   - 让 `vehicle.gd` / `boat.gd` / `windrunner.gd` 统一切换到 `core/ik/socket_arm_ik.gd` 与 `core/contracts/socket_contract.gd`；
   - 让 `island.gd` / `shrines.gd` / `metropolis.gd` 统一切换到 `core/world/grounding_placer.gd`；
   - 拆分 `game.gd`（输入/状态机/存档/载具对接进 `core/`，业务胶水进 `games/skywake/`）。
3. **阶段 3（按垂直切片逐块定制精品内容）**：
   - 冻结 `data/skywake/slice_charter.yaml`，逐个用外部专业 3D 资产替换占位/低模资产，按 `Gate 1 → Gate 2 → Gate 4` 逐项锁入黄金基线。
