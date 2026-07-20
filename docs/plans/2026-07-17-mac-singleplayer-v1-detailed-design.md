# Mac 单机搜打撤垂直切片实施计划

> **For Codex:** REQUIRED SUB-SKILL: Use `executing-plans` to implement this plan task-by-task. Implement behavior with tests first, review each task's diff, and do not begin bulk asset generation before the gray-box gate passes.

**Goal:** 在 macOS 上交付一个可断网游玩的原创 2.5D 小动物废土搜打撤垂直切片，完整支持基地整备、实时射击、搜索背包、敌人 AI、成功撤离、死亡损失和本地成长，并用一份可审计清单覆盖全部角色、战场、UI、特效、音乐和音效素材。

**Architecture:** 使用 Godot 4.7.1 和 GDScript。3D 表现层负责输入、动画、物理和声音，纯 GDScript 领域层负责库存事务、伤害、战利品、结算和存档模型。键鼠只产生 `PlayerIntent`，所有关键变更通过本地 `RaidAuthority` 执行，使手机输入能够替换、未来服务端权威能够接管，而第一版不承担联网同步复杂度。

**Tech Stack:** Godot 4.7.1 stable、GDScript、Mobile renderer、GLB/glTF、Python 3.13 资产管线、Blender Python（需安装）、FFmpeg 8.1、Codex imagegen、可选 Meshy/ElevenLabs API。第一版从素材源头限制三角面、材质、贴图、粒子、音频内存和并发数。

---

## 实现状态（2026-07-20）

当前仓库已经从计划文档进入可运行源码阶段：旧货场、四类武器、五类敌人、点击移动/点击射击、八方向多状态角色动作、搜索与背包、两种撤离、结算与本地存档、可进入诊所以及战斗轨迹/受击反馈均已实现，并接入 326 项已批准素材。

状态不能等同于第一阶段最终完成：Gate A 的射击和移动链路、Gate B 的单局规则闭环已有自动化证据；Gate C 的正式内容已经接入，但“新玩家无解释完成首局”仍缺人工记录；Gate D 尚缺性能基准、macOS 导出与签名公证、断网导出包回归和 10 局人工连续游玩。因此当前公开内容是开发源码快照，不是 Mac 候选发行包。

本轮公开发布入口和验证记录见仓库根目录 `README.md`、`CHANGELOG.md` 与 `docs/reviews/2026-07-20-public-repository-release.md`。

## 1. 第一版定义

### 1.1 一句话体验

玩家扮演暂定名为“灰尾”的沙狐拾荒员，从安全基地进入旧货场，在 18 分钟内搜索废料和补给、判断是否与敌人交火，并把有限背包中的高价值物资带到撤离点。

“灰尾”和所有名称都是可替换占位内容，不构成后续必须保留的世界观设定。

### 1.2 必须交付

- Mac 上用 WASD 移动、鼠标瞄准和射击。
- 一个基地、一张完整地图、一条完整成长闭环。
- 12–18 分钟单局；默认倒计时 18 分钟。
- 搜索容器、地面拾取、二维格子背包、安全箱和重量。
- 4 类武器、4 类普通敌人、1 名精英敌人。
- 两种撤离方式、成功/死亡/主动中止结算。
- 本地版本化存档、设置、暂停和异常退出恢复。
- 低多边形 3D 灰盒可以被正式资源逐项替换。
- 可重复执行的内容校验、无窗口测试、性能采样和 Mac 导出。

### 1.3 明确不做

- 不做联网代码、房间、账号、云存档或服务端。
- 不做随机生成整张地图，只对布景、敌人和物资做带种子的变化。
- 不做肢体血量、弹道下坠、穿墙、枪械附件、品质词缀或武器耐久。
- 不做潜行击杀、近战连招、技能树、宠物、载具或完整剧情。
- 不做超过一个可玩角色，不做角色选择界面。
- 不做触屏 UI；只确保输入和布局边界允许第二阶段替换。
- 不做商店经济模拟；补给柜仅提供防破产的固定基础物资。

### 1.4 成功标准

以下条件必须同时满足，才算第一阶段完成：

1. 新玩家能在不看开发文档的情况下完成整备、出击、搜索和至少一次撤离尝试。
2. 成功撤离把风险物品正确放入基地仓库；阵亡只保留安全箱物品；两条路径均无复制或丢档。
3. 相同种子生成相同的物资/敌人选择和位置索引；不同种子有可感知变化。
4. 连续自动运行 20 次单局状态模拟无崩溃、负数堆叠、重复实例 ID 或非法结算。
5. 手工连续游玩 10 局无阻断错误；从第 3 局起不再需要开发者控制台修复状态。
6. 基准 Mac 在 1920×1200、目标质量档、最重战斗点保持 60 FPS；1% low 不低于 45 FPS。
7. 导出的 macOS 包在断网、非编辑器环境可启动、存档、退出、重开并继续游戏。
8. 所有正式候选资产在清单中有来源、哈希、许可字段和人工审核状态。

## 2. 内容预算

| 类别 | 第一版数量 | 说明 |
|---|---:|---|
| 可玩角色 | 1 | 沙狐占位角色；固定被动“敏锐听觉” |
| 地图 | 1 | 旧货场，256m × 256m |
| 兴趣点 | 6 | 诊所、仓库、修车场、水塔、检查站、废料坑 |
| 出生区 | 3 | 每局选 1 个，远离即时交火 |
| 撤离点 | 2 | 西门常规撤离；涵洞条件撤离 |
| 武器 | 4 | 手枪、冲锋枪、霰弹枪、半自动步枪 |
| 敌人 | 5 | 4 个普通原型 + 1 名精英 |
| 物品定义 | 30 | 弹药、医疗、材料、任务物、贵重品 |
| 容器 | 5 | 工具箱、医疗箱、储物柜、木箱、精英箱 |
| 基地设施 | 3 | 仓库、工作台、补给柜 |
| 简短任务 | 3 | 教学、第一次制作、击败精英并撤离 |
| 音乐 | 3 条循环 | 基地、潜行探索、战斗层 |
| 环境循环 | 8 条 | 基地和地图兴趣点；按区域切换 |
| 音效 | 85 个 | 枪械、脚步、UI、容器、敌人和反馈 |
| 运行时 2D 图片 | 71 张 | 头像、物品、状态、任务、设施、撤离和加载图 |
| 3D 角色基础模型 | 6 个 | 1 个玩家、4 个普通敌人、1 个精英；共享两套骨骼 |
| 环境模块与道具 | 95 个 | 用模块复用、图集和 MultiMesh 组成基地与战场 |
| 动画片段 | 25 个共享片段 | 双足 19 个、四足 6 个；角色间复用 |
| 运行时特效 | 18 组 | 枪口、命中、受击、搜索、医疗、撤离和环境 |

数量是上限，不是最低消费。若某项不能改善核心循环，不因表中有预算而强行填满。

## 3. 玩家流程与状态机

### 3.1 应用流程

```mermaid
stateDiagram-v2
    [*] --> Boot
    Boot --> MainMenu
    MainMenu --> Base
    Base --> Loadout
    Loadout --> RaidLoading: 确认出击
    RaidLoading --> RaidActive
    RaidActive --> RaidExtracting: 进入撤离区
    RaidExtracting --> RaidActive: 离开或受阻
    RaidExtracting --> RaidSuccess: 倒计时完成
    RaidActive --> RaidDeath: 生命归零
    RaidActive --> RaidAborted: 主动放弃
    RaidSuccess --> Result
    RaidDeath --> Result
    RaidAborted --> Result
    Result --> Base
```

切换状态必须通过 `AppStateMachine.request_transition()`；场景按钮不能直接更换主场景并自行写存档。

### 3.2 单局状态

`RaidState` 只允许：`PREPARING`、`ACTIVE`、`EXTRACTING`、`SUCCEEDED`、`DEAD`、`ABORTED`。终态不可返回 `ACTIVE`，结算只允许执行一次并记录 `settlement_id`。

异常退出时保存 `RaidSnapshot`。下次启动允许“继续未完成出击”或“按主动放弃结算”；不得静默清空背包，也不得把风险物品免费送回仓库。

## 4. 操作、镜头与可读性

### 4.1 Mac 默认按键

| 操作 | 默认输入 |
|---|---|
| 方向移动 | W/A/S/D |
| 移动到目标位置 | 鼠标左键点击地面 |
| 瞄准方向 | 鼠标投射到地面平面 |
| 射击目标 | 鼠标左键点击敌人 |
| 精确瞄准 | 鼠标右键按住 |
| 换弹 | R |
| 交互/搜索 | E |
| 冲刺 | Shift 按住 |
| 背包 | Tab |
| 快速使用 | 1–4 |
| 暂停 | Esc |

第一版不设计跳跃、翻滚或自动射击。左键对地面和敌人使用同一条主操作射线：命中可行走层时设置移动目标，命中敌人点击代理时提交一次攻击；WASD 输入会取消未完成的点击路径。所有输入先写入 `PlayerIntent`，再由 `LocalRaidAuthority` 验证体力、弹药、状态和交互距离。

### 4.2 镜头

- 正交投影，初始旋转约 X=-55°、Y=45°，参数可调但游戏中不允许自由旋转。
- 鼠标靠近屏幕边缘时不平移；镜头只平滑跟随玩家，避免移动端迁移时出现额外控制负担。
- 精确瞄准时镜头沿瞄准方向偏移最多 2.5m，松开后回中。
- 屋顶或高遮挡物挡住玩家时淡出到 15%–25% 不透明度；离开后恢复。
- 准星颜色必须区分可射击、被遮挡和超出有效距离三种状态。

### 4.3 视觉信息优先级

敌我轮廓、准星、子弹命中、受击方向、可交互高亮和撤离边界优先于装饰特效。低血量滤镜不得盖住准星或容器 UI。颜色不是唯一提示手段，危险和可交互状态同时使用图形/动画。

## 5. 战斗设计

### 5.1 第一版武器模型

首版使用射线命中，不模拟弹道下坠。开火流程：验证状态 → 扣除弹匣 → 计算散布 → 物理射线 → 伤害服务 → 反馈事件 → 声音事件。表现节点不得直接扣敌人生命。

以下数值是起始调参，不是最终平衡：

| 武器 | 单发基础伤害 | 射速/分钟 | 弹匣 | 有效距离 | 定位 |
|---|---:|---:|---:|---:|---|
| 旧式手枪 | 24 | 360 | 12 | 18m | 便宜可靠、基础补领 |
| 短管冲锋枪 | 15 | 720 | 30 | 14m | 近距离压制、耗弹快 |
| 泵动霰弹枪 | 8×8 弹丸 | 75 | 5 | 8m | 贴身高爆发、换弹慢 |
| 半自动步枪 | 34 | 260 | 10 | 28m | 中远距离准确、声音大 |

弹药按 `light`、`shell`、`rifle` 三类处理。武器绑定弹药类型，第一版没有穿甲等级和弹种变体。

### 5.2 命中、护甲和状态

- 角色基础生命 100；不区分身体部位。
- 护甲提供一条独立耐久，按 `absorbed = min(incoming * armor_ratio, armor)` 吸收，剩余伤害进入生命。
- 生命降至 0 立即进入死亡状态，禁止继续输入、拾取或撤离。
- 第一版只有一个异常状态“流血”：每 2 秒造成固定伤害，绷带解除。
- 医疗使用有 1.2–2.5 秒动作锁；受击不会自动取消，但冲刺和射击会取消并不消耗物品。
- 玩家和敌人共用 `DamageService`，只有阵营规则不同。

### 5.3 后坐力与散布

不模拟复杂枪管物理。连续射击增加散布，停止射击后按曲线恢复；右键瞄准降低移动速度并减少散布。视觉后坐力只做轻微相机/武器摆动，不能使斜俯视镜头晕动。

### 5.4 声音即玩法

每次枪声、冲刺脚步、普通脚步、翻箱和爆炸生成 `NoiseEvent(position, radius, category, source_faction)`。AI 只响应规则层声音事件，不读取 AudioStream 播放状态。

主角被动“敏锐听觉”把未在视野内但足够响的事件显示为短暂方向弧，不显示精确距离和敌人轮廓。该功能也承担听障辅助，不允许完全依赖音频才能游玩。

## 6. 敌人 AI

### 6.1 原型

| 原型 | 主要行为 | 反制 |
|---|---|---|
| 翻找者 | 近战追击，生命低 | 保持距离 |
| 游荡枪手 | 手枪点射，边打边退 | 压近或借掩体 |
| 守卫 | 步枪守住兴趣点，反应较慢 | 绕侧面或制造声音 |
| 猎犬 | 快速近身、生命低、听觉远 | 优先击杀 |
| 场主（精英） | 霰弹枪、护甲高、召集附近敌人 | 拉开距离、利用障碍 |

### 6.2 状态机

`IDLE/PATROL → INVESTIGATE → ENGAGE → SEARCH → RETURN`，任意非死亡态可进入 `DEAD`。

- 视觉感知使用距离、视野角和无遮挡射线，每 0.1–0.2 秒分批更新，不要求每帧全量检测。
- 听觉接收 `NoiseEvent`，记录最后已知位置并进入调查。
- 交战时根据武器有效距离、可见性、生命和掩体点选择接近、保持、后退或换弹。
- 失去目标后在最后位置搜索 4–8 秒，再返回巡逻区域。
- 同屏目标最多 18 个普通敌人和 1 名精英；超预算时不继续激活远处单位。

第一版不做行为树编辑器、队形、复杂投掷物策略或跨地图追踪。

## 7. 搜索、物资与背包

### 7.1 容器交互

玩家在 1.8m 内、没有死亡、没有冲刺时可搜索。首次搜索有 0.8–1.8 秒进度；容器打开后显示本局已生成的物品，不因反复关闭而重抽。

容器定义：工具箱偏材料，医疗箱偏治疗，储物柜混合，木箱偏弹药，精英箱偏贵重品。生成由 `raid_seed + spawn_id + loot_table_id` 派生，顺序稳定且可复现。

### 7.2 物品模型

静态 `ItemDefinition` 与运行时 `ItemInstance` 分开：

```gdscript
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var category: StringName
@export var grid_size: Vector2i = Vector2i.ONE
@export var unit_weight: float = 0.1
@export var stack_limit: int = 1
@export var base_value: int = 0
@export var icon: Texture2D
@export var world_scene: PackedScene
@export var tags: Array[StringName] = []
```

```gdscript
class_name ItemInstance
extends RefCounted

var instance_id: String
var definition_id: StringName
var stack_count: int = 1
var runtime_data: Dictionary = {}
```

武器的 `runtime_data` 第一版只保存弹匣余量；不保存品质、附件或耐久。

### 7.3 格子背包

- 背包默认 8×6 格，安全箱 2×2 格，仓库 12×10 格。
- 物品占 `grid_size`，第一版不能旋转。
- 可堆叠物品优先合并到未满堆叠，再寻找空位。
- 移动、拆分、合并、丢弃必须走 `InventoryTransaction`，先验证后一次提交。
- 任何失败事务不得改变源或目标库存。
- 负重软上限 20kg：超过后冲刺消耗增加；硬上限 30kg：禁止继续拾取会超限的物品。

### 7.4 死亡与安全箱

出击时记录 `RaidLoadoutSnapshot`。成功撤离保留角色身上和背包中的全部实例；死亡/主动放弃仅把安全箱实例带回，其余风险实例销毁。基地仓库中的未携带物品永不受单局结果影响。

基础手枪、一个弹匣和小绷带可在补给柜免费或近乎免费补领，但玩家同时只能持有一套补领装备，避免刷取出售。

## 8. 撤离、结算与基地

### 8.1 撤离点

- **西门：** 始终开放，玩家在范围内停留 10 秒；受到伤害不清零，但离开范围会取消。
- **排水涵洞：** 需要本局找到“保险丝”，停留 6 秒；路线更短但空间狭窄。
- 进入撤离区时 UI 显示名称、条件和倒计时；敌人可以继续攻击。
- 单局计时归零按死亡等价失败结算，但结果原因标记为 `TIMEOUT`。

### 8.2 结算

结算生成不可重复的 `settlement_id`，按终态应用一次库存事务：

```gdscript
class_name RaidResult
extends RefCounted

var settlement_id: String
var raid_id: String
var outcome: StringName
var elapsed_seconds: float
var extracted_instance_ids: Array[String]
var secured_instance_ids: Array[String]
var lost_instance_ids: Array[String]
var kills_by_enemy_id: Dictionary
var discovered_poi_ids: Array[StringName]
```

结算页显示带回价值、损失物品、击杀、探索兴趣点和任务进度，不提供付费挽回或随机奖励。

### 8.3 基地

基地只保留三个可交互设施：

- **仓库：** 整理物品和装备出击栏。
- **工作台：** 用明确配方制作弹药、绷带和保险丝；第一版只有 6 个配方。
- **补给柜：** 补领基础手枪套装；固定兑换少量基础物资。

设施升级只做工作台 1→2 一次升级，用于证明“带回材料改善基地”成立。无建造摆放、等待计时或离线收益。

## 9. 地图详细设计

### 9.1 空间结构

旧货场为 256m × 256m 的手工灰盒地图，采用 32m 模块分区。外围路线低风险低收益，中心仓库和修车场高风险高收益；任何出生点到常规撤离点至少存在两条可通路线。

| 兴趣点 | 战斗命题 | 主要物资 |
|---|---|---|
| 废弃诊所 | 室内短视距、两个入口 | 医疗 |
| 中央仓库 | 多排货架、中心高价值区 | 混合/任务物 |
| 修车场 | 开阔院落与车辆掩体 | 工具/材料 |
| 水塔 | 远距离守卫视线 | 贵重品 |
| 旧检查站 | 狭窄入口和守卫 | 弹药 |
| 废料坑 | 高低边缘、猎犬群 | 制作材料 |

### 9.2 生成策略

固定：地形、建筑、主路线、导航、兴趣点、出生区和撤离区。带种子变化：容器内容、地面物资、敌人原型与巡逻起点、非阻断小型布景。

程序化布景不得堵塞导航主通道、出生安全区或撤离区。每个生成结果必须通过：导航连通、出生到撤离可达、关键点无重叠、活动单位预算和资源缺失校验。

### 9.3 遮挡与碰撞

- 所有可阻挡射线的物体必须属于 `world_solid` 物理层。
- 纯装饰不得有复杂网格碰撞，使用简化盒体或无碰撞。
- 屋顶分组 `occluder_fade`，仅表现层淡出，不改变物理遮挡。
- 掩体点由地图作者放置并带朝向/高度标签；AI 不实时推导任意掩体。

## 10. 技术架构

### 10.1 推荐目录

```text
.
├── project.godot
├── export_presets.cfg
├── assets/
│   ├── audio/{music,sfx}/
│   ├── generated/{draft,approved}/
│   ├── manifests/asset_manifest.yaml
│   ├── models/{characters,environment,items}/
│   ├── textures/
│   └── ui/
├── content/
│   ├── enemies/
│   ├── items/
│   ├── loot_tables/
│   ├── maps/
│   ├── recipes/
│   └── weapons/
├── scenes/
│   ├── bootstrap/bootstrap.tscn
│   ├── base/base.tscn
│   ├── raid/raid.tscn
│   ├── maps/scrapyard/scrapyard.tscn
│   ├── characters/{player,enemies}/
│   ├── interactables/
│   └── ui/
├── src/
│   ├── app/
│   ├── authority/
│   ├── combat/
│   ├── content/
│   ├── domain/{inventory,loot,raid,save}/
│   ├── gameplay/{ai,characters,interaction}/
│   ├── map/
│   ├── platform/
│   └── ui/
├── tests/
│   ├── run_all.gd
│   ├── support/
│   ├── unit/
│   └── integration/
├── tools/
│   ├── assets/
│   ├── content/
│   └── map/
└── build/
```

`assets/generated/draft/` 不得被正式场景引用；只有清单状态为 `approved` 且进入 `approved/` 的资产才能进入发布导出。

### 10.2 Autoload

仅使用四个 Autoload：

- `AppStateMachine`：应用状态和场景切换。
- `ContentRegistry`：静态定义索引及启动校验。
- `SaveRepository`：版本化读写、备份、迁移和原子提交。
- `AudioDirector`：音乐层、总线和全局音量设置。

不要建立万能 `GameManager`，也不要用全局 EventBus 连接所有系统。局部信号在场景所有者内连接。

### 10.3 输入与本地权威

```gdscript
class_name PlayerIntent
extends RefCounted

var move: Vector2
var aim_world: Vector3
var wants_fire: bool
var wants_aim: bool
var wants_reload: bool
var wants_sprint: bool
var interact_target_id: String
var quick_slot: int = -1
```

```gdscript
class_name RaidAuthority
extends RefCounted

func submit_player_intent(actor_id: String, intent: PlayerIntent) -> void:
    pass

func request_inventory_transaction(request: InventoryRequest) -> InventoryResult:
    return InventoryResult.new()

func request_extraction(actor_id: String, zone_id: StringName) -> bool:
    return false
```

阶段一实现 `LocalRaidAuthority`。未来服务端可替换权威端，但这不是要求把每次移动写成可序列化命令，也不要求第一版实现预测/回滚。

### 10.4 静态内容和运行时状态

- `Resource/.tres`：武器、物品、敌人、配方、战利品表等编辑期定义。
- `RefCounted`/Dictionary DTO：物品实例、库存、角色状态、RaidSnapshot 和结果。
- Node/场景：视觉、碰撞、输入、动画、AudioStreamPlayer 和交互区域。

内容 ID 永远使用稳定英文 `snake_case`，显示名可本地化。存档只保存 ID 和运行时字段，不序列化 PackedScene 或 Resource 路径作为业务身份。

## 11. 存档和异常处理

### 11.1 文件

```text
user://profile.json
user://profile.backup.json
user://raid_snapshot.json
user://settings.cfg
```

`profile.json` 顶层至少包含 `schema_version`、`profile_id`、`last_settlement_id`、仓库、装备、任务和设施等级。

### 11.2 原子写入

先写 `profile.tmp.json`，完整解析并校验后替换正式文件；替换前把上一个有效版本写入 backup。遇到损坏时先加载 backup 并明确告知用户，禁止自动创建空档覆盖证据。

### 11.3 迁移

每个 schema 版本只提供单向 `N → N+1` 迁移。测试至少包含当前版本、上一版本和未知未来版本。未知未来版本必须拒绝加载，不得猜测降级。

## 12. 音频、UI 和无障碍

音频总线：`Master`、`Music`、`SFX`、`UI`、`Ambience`。同时播放的战斗 SFX 上限 20，环境循环上限 4；同类脚步和命中音按距离与优先级抢占。

音乐用基地、探索、战斗三个循环。战斗层根据最近 5 秒内敌对目标、受击和开火强度平滑混入，不随每个敌人状态频繁切歌。

HUD 仅显示：生命/护甲、武器/弹匣、快速栏、重量、撤离目标、单局时间和交互提示。背包打开时游戏暂停；未来联网版再改为不暂停。

设置至少包含：主音量/音乐/音效、鼠标灵敏度、准星尺寸、屏幕震动强度、受击方向提示、全屏/窗口、分辨率和帧率上限。

## 13. 性能预算

Mac 第一版按未来手机友好的资源预算制作。开发者以导出构建的采样数据判定是否达标，编辑器帧率不作为发布依据。

### 13.1 发布预算

| 指标 | 常态目标 | 峰值上限 | 验证场景 |
|---|---:|---:|---|
| 帧率 | 60 FPS | 1% low ≥45 FPS | 中央仓库 12 敌人交火 |
| 主线程帧时间 | ≤8 ms | ≤11 ms | 同上 |
| GPU 帧时间 | ≤10 ms | ≤14 ms | 同上 |
| 可见三角面 | ≤250k | ≤400k | 水塔俯视中央仓库 |
| Draw calls | ≤250 | ≤350 | 同上 |
| 同时激活敌人 | 12 | 19 | 精英警报测试 |
| 同时存在粒子 | ≤250 | 400 | 霰弹枪与多目标命中 |
| 3D 声音并发 | ≤16 | 20 | 枪战与环境声叠加 |
| GPU 贴图占用 | ≤280 MB | 350 MB | 完整旧货场 |
| 进程常驻内存 | ≤1.2 GB | 1.5 GB | 连续游玩三局后 |
| 音频解码内存 | ≤64 MB | 96 MB | 战斗音乐混入时 |
| Mac 包体 | ≤450 MB | 600 MB | Debug 资源剔除后的候选包 |

基准分辨率为 1920×1200，Godot Mobile renderer，目标质量档关闭实时 GI、SSR、SSAO、体积雾和景深。玩家可在设置中关闭阴影、降低渲染比例和限制到 30 FPS。

### 13.2 模型预算

| 模型类型 | LOD0 三角面 | LOD1 | LOD2 | 材质槽 |
|---|---:|---:|---:|---:|
| 玩家含装备 | ≤12k | ≤6k | ≤2.5k | ≤2 |
| 普通双足敌人 | ≤8k | ≤4k | ≤1.6k | 1 |
| 四足猎犬 | ≤6k | ≤3k | ≤1.2k | 1 |
| 精英敌人 | ≤12k | ≤6k | ≤2.5k | ≤2 |
| 武器 | ≤3k | ≤1.5k | ≤600 | 1 |
| 搜索容器/大型掩体 | ≤2.5k | ≤1k | ≤400 | 1 |
| 普通环境道具 | ≤800 | ≤300 | 可剔除 | 1 |
| 小型拾取代理 | ≤300 | 不需要 | 可剔除 | 1 |

重复超过 8 次的静态小道具和植被用 MultiMesh。建筑模块共享材质图集；碰撞使用盒体、胶囊或简化凸包，禁止用高模网格作为碰撞体。LOD 切换按屏幕占比配置，并用 10% hysteresis 避免边界抖动。

### 13.3 贴图与材质预算

- 玩家和精英各使用一套 1024×1024 ORM/Albedo 图集；普通敌人共享一套 1024 图集并用颜色参数区分。
- 环境使用最多 4 张 2048×2048 图集：建筑、工业道具、自然道具、标识/贴花。
- 普通独立道具贴图上限 512×512；小型拾取代理上限 256×256。
- 物品图标源图 512×512，导入尺寸 256×256；HUD 状态图标导入尺寸 64×64。
- 加载图为 1920×1080 WebP/压缩纹理，只在加载界面驻留，进入 Raid 后释放。
- 单个普通材质只用 Albedo + 合并 ORM；法线贴图只给角色、武器和大型兴趣点道具。
- 透明材质仅用于粒子、少量玻璃和淡出屋顶。植被优先 alpha scissor，禁止大面积 alpha blend。

### 13.4 灯光、特效和地图预算

- 场景只保留一个投射阴影的 DirectionalLight3D，阴影贴图 2048，最大距离 45m。
- 枪口光持续不超过 0.05 秒且不投射阴影；室内灯使用烘焙亮度或无阴影灯。
- 环境遮蔽烘进贴图或顶点色，不启用实时 SSAO。
- 特效统一进入对象池。弹孔最多 32 个、伤害数字最多 12 个、弹壳最多 24 个，超限回收最旧实例。
- 地图按兴趣点分组激活。距玩家 65m 外的敌人进入休眠，45m 外的装饰动画暂停，屏幕外粒子停止发射。
- AI 感知分档：近距离 10 Hz、中距离 4 Hz、远距离 1 Hz；休眠敌人不运行 NavigationAgent3D avoidance。
- 枪弹使用射线。表现层从对象池取枪口、曳光和命中特效，不创建长期刚体。

### 13.5 音频预算

- 音乐和超过 10 秒的环境循环使用流式 OGG；短音效按需预载。
- 单声道 3D 音效使用 44.1 kHz OGG；UI 可使用 32 kHz。只有需要瞬态细节的最终枪声保留高质量编码。
- 同类脚步每个角色最多一个播放实例；连续命中合并或抢占低优先级音效。
- 地图只维持最近的 2 个区域环境声和 1 个全局风声，切换采用 0.5–1 秒淡入淡出。

### 13.6 自动性能门

`assets/manifests/asset_budget.yaml` 保存上述硬上限。`pipeline.py validate --release` 检查图片尺寸、模型三角面/材质槽、音频采样率/时长、文件体积和清单状态。`tools/performance/run_benchmark.gd` 输出 `build/reports/performance.json`；任何峰值超限都会让发布验证返回非零退出码。

开发者每次加入一个素材批次后都运行导入和基准测试。若性能下降超过 5%，先定位新增素材或场景引用，再继续下一批。

## 14. 资源自动化详细设计

### 14.1 清单

`assets/manifests/asset_manifest.yaml` 每项：

```yaml
- id: prop_rusty_toolbox_a
  kind: model
  purpose: searchable_container
  status: draft
  provider: meshy
  provider_model: latest-lowpoly
  prompt: "original low-poly rusty field toolbox, closed lid, no logos"
  prompt_sha256: "pending"
  source_file_sha256: "pending"
  license_basis: "review_required"
  generated_at: "pending"
  reviewer: ""
  targets:
    format: glb
    max_triangles: 3500
    max_texture: 1024
    unit_height_m: 0.45
  output: assets/generated/draft/prop_rusty_toolbox_a.glb
```

`status` 只允许 `requested/draft/rejected/approved/retired`。发布校验拒绝 `review_required`、空哈希或被正式场景引用的 draft。

### 14.2 提供方适配器

`tools/assets/pipeline.py` 提供统一命令，但每类提供方独立：

```text
python3 tools/assets/pipeline.py plan --kind all
python3 tools/assets/pipeline.py generate --provider meshy --ids prop_rusty_toolbox_a
python3 tools/assets/pipeline.py generate --provider eleven_sfx --ids sfx_toolbox_open
python3 tools/assets/pipeline.py postprocess --ids prop_rusty_toolbox_a
python3 tools/assets/pipeline.py validate --release
```

- `codex_imagegen` 适配器只生成任务包和目标路径；由当前 Codex 会话调用 imagegen 后登记输出。没有外部 API 凭据时，不虚构“一键 CLI 调用”。
- `meshy` 使用 `MESHY_API_KEY`，请求低多边形 GLB，轮询成功后下载到 draft。
- `eleven_sfx` 使用 `ELEVENLABS_API_KEY` 调用 sound-generation。
- `eleven_music` 使用同一密钥生成无歌词音乐候选；付费权限不足时标记 blocked，不影响灰盒开发。

所有远程任务都保存非敏感 job ID 和错误摘要，不保存密钥。失败最多自动重试两次，之后要求人工判断，避免无限消耗额度。

### 14.3 3D 后处理

安装 Blender 后由 `tools/assets/blender/postprocess.py` 执行：单位换算为米、应用变换、原点落地、删除空材质、限制材质槽、生成简化碰撞代理、按预算减面、导出 GLB。角色使用固定骨骼模板；AI 生成角色网格不得直接进入动画生产。

### 14.4 音频后处理

FFmpeg 完成：裁切静音、峰值保护、目标响度、单声道/立体声策略、OGG 转码和循环长度报告。枪声保留 WAV/高质量 OGG，UI 与环境按体积优先压缩。循环接缝由脚本检测波形跳变，再由人工游戏内试听。

### 14.5 地图工具

`tools/map/build_scrapyard.gd` 从 `content/maps/scrapyard_layout.json` 读取模块、兴趣点和布景插槽，按 seed 放置非阻断装饰、容器和敌人标记。工具输出场景和 `map_build_report.json`，报告必须包含：导航连通、出生到撤离路径、重叠、实例数量、资源缺失和预算。

### 14.6 素材完成定义与美术基准

一项素材只有同时满足以下条件才算完成：

1. `asset_manifest.yaml` 记录唯一 ID、用途、提示词哈希、生成服务、源文件哈希、授权依据和审核人。
2. 源文件进入 `assets/generated/approved/`，游戏导入文件进入对应正式目录。
3. 自动校验通过尺寸、三角面、材质槽、音频和文件大小预算。
4. 素材在目标场景中通过实际镜头距离、灯光、动画和音量测试。
5. 开发者保存一张游戏内验收截图或一条试听记录，并把路径写回清单。

统一视觉语言：圆润但不幼儿化的小动物轮廓、旧工业设备、低饱和沙土与锈红环境、青绿色医疗/安全提示、琥珀色危险提示。角色头部和武器轮廓在 2.5D 镜头下要能在 80–140 像素高度辨认。所有生成提示词都包含 `original character, no text, no logo, no copyrighted costume, low-poly game asset`。

颜色表只使用 12 个主色和 8 个材质色阶。环境依靠轮廓、明暗和贴花变化，禁止为每个道具建立独立高分辨率材质。

### 14.7 角色图片、模型与动画清单

#### 14.7.1 角色素材

| ID | 角色/用途 | 2D 图片 | 3D 基础模型 | 变体 | LOD0 上限 |
|---|---|---|---|---:|---:|
| `char_player_graytail` | 玩家沙狐“灰尾” | 三视图 2048、头像 512、头像缩略图 128 | 双足模块化角色 | 1 | 12k |
| `enemy_rummager` | 近战翻找者 | 三视图 1600、结果页头像 256 | 双足轻装角色 | 2 个配色 | 8k |
| `enemy_gunner` | 游荡枪手 | 三视图 1600、结果页头像 256 | 与翻找者共享骨架 | 2 个配色 | 8k |
| `enemy_guard` | 步枪守卫 | 三视图 1600、结果页头像 256 | 双足重装角色 | 2 个配色 | 8k |
| `enemy_hound` | 四足猎犬 | 侧/前参考 1600、结果页头像 256 | 四足角色 | 2 个配色 | 6k |
| `enemy_foreman` | 精英场主 | 三视图 2048、结果页头像 256 | 双足精英角色 | 1 | 12k |

三视图属于制作参考，不进入游戏导出。头像源图由 imagegen 生成后统一裁切；缩略图从批准头像派生，禁止再次生成导致造型漂移。玩家、翻找者、枪手、守卫和场主使用同一双足骨骼；猎犬使用一套四足骨骼。

#### 14.7.2 双足共享动画 19 个

```text
anim_biped_idle_unarmed
anim_biped_idle_pistol
anim_biped_idle_longgun
anim_biped_walk
anim_biped_run
anim_biped_aim
anim_biped_fire_pistol
anim_biped_fire_smg
anim_biped_fire_shotgun
anim_biped_fire_rifle
anim_biped_reload_pistol
anim_biped_reload_smg
anim_biped_reload_shotgun
anim_biped_reload_rifle
anim_biped_interact
anim_biped_use_medical
anim_biped_hit
anim_biped_death_a
anim_biped_death_b
```

#### 14.7.3 四足共享动画 6 个

```text
anim_hound_idle
anim_hound_walk
anim_hound_run
anim_hound_bite
anim_hound_hit
anim_hound_death
```

动画以 30 FPS 导出，无 root motion；代码控制位移。静止、移动和瞄准通过 AnimationTree 混合。非玩家角色距镜头 35m 后把动画更新频率降为 15 FPS，55m 后暂停骨骼动画。

### 14.8 战场图片与 3D 环境素材清单

#### 14.8.1 战场和基地图片

| ID | 内容 | 尺寸 | 运行时用途 |
|---|---|---:|---|
| `img_keyart_base_dusk` | 黄昏基地、工作台和沙狐背影 | 1920×1080 | 主菜单/基地加载图 |
| `img_keyart_scrapyard_raid` | 旧货场、仓库、水塔和交火剪影 | 1920×1080 | 出击加载图 |
| `img_keyart_raid_result` | 背包、撤离信号和废料桌面 | 1920×1080 | 结算背景，可低清模糊 |
| `ref_map_scrapyard_overview` | 旧货场俯视布局与路线 | 2048×2048 | 制作参考，不导出 |
| `ref_poi_clinic` | 废弃诊所构图 | 1600×900 | 制作参考 |
| `ref_poi_warehouse` | 中央仓库构图 | 1600×900 | 制作参考 |
| `ref_poi_garage` | 修车场构图 | 1600×900 | 制作参考 |
| `ref_poi_watertower` | 水塔构图 | 1600×900 | 制作参考 |
| `ref_poi_checkpoint` | 旧检查站构图 | 1600×900 | 制作参考 |
| `ref_poi_scrappit` | 废料坑构图 | 1600×900 | 制作参考 |
| `ui_minimap_scrapyard` | 从灰盒地图正交渲染的简化地图 | 1024×1024 | 游戏内地图 |

AI 生成图只负责气氛和构图。开发者从 Godot 地图生成最终小地图，保证碰撞、道路和撤离点与实际场景一致。

#### 14.8.2 环境 3D 模块 95 个

| 分组 | 数量 | ID 范围与内容 |
|---|---:|---|
| 地面/道路 | 12 | `env_ground_01..06`、`env_road_01..06`：沙土、碎石、沥青、泥地、直路、弯道、路口和坡面 |
| 建筑模块 | 24 | `env_building_01..24`：实体墙、窗墙、门框、墙角、地板、屋顶、楼梯、梁柱 |
| 围栏/门 | 10 | `env_fence_01..06`、`env_gate_01..04`：铁网、铁皮、木栅和可开关门 |
| 搜索容器 | 5 | `container_toolbox`、`container_medbox`、`container_locker`、`container_crate`、`container_elite` |
| 掩体/工业道具 | 20 | `env_cover_01..12`、`env_industrial_01..08`：车辆残骸、沙袋、桶、托盘、货架、发电机和管道 |
| 兴趣点标志物 | 6 | `landmark_clinic`、`landmark_warehouse`、`landmark_garage`、`landmark_watertower`、`landmark_checkpoint`、`landmark_scrappit` |
| 植被/碎屑 | 10 | `env_nature_01..05`、`env_debris_01..05`：枯草、灌木、石块、纸屑和金属碎片 |
| 基地设施 | 8 | `base_stash_01..02`、`base_workbench_01..03`、`base_supply_01..02`、`base_deploy_terminal` |

地面和建筑模块由 Blender 模板生成，不用 Text-to-3D。Meshy 只生成轮廓不规则的车辆残骸、发电机、货架等道具草模。建筑、碰撞和导航依赖人工可控尺寸，生成式 3D 不参与主路线结构。

所有兴趣点标志物是由模块组合成的 PackedScene，不新增独立大贴图。地图装饰变体通过旋转、缩放范围 0.9–1.1 和顶点色完成。

### 14.9 物品图片和世界模型清单

第一版固定 30 个物品定义，每个物品需要 512×512 源图和 256×256 运行时图标：

| 类别 | 数量 | ID 与显示名 |
|---|---:|---|
| 武器 | 4 | `weapon_pistol` 旧式手枪、`weapon_smg` 短管冲锋枪、`weapon_shotgun` 泵动霰弹枪、`weapon_rifle` 半自动步枪 |
| 弹药 | 3 | `ammo_light` 轻型弹药、`ammo_shell` 霰弹、`ammo_rifle` 步枪弹 |
| 医疗 | 4 | `med_bandage` 绷带、`med_smallkit` 小医疗包、`med_largekit` 野战医疗包、`med_armor_patch` 护甲补片 |
| 制作材料 | 11 | `mat_scrap` 废金属、`mat_cloth` 旧布、`mat_wire` 铜线、`mat_circuit` 电路板、`mat_fuse` 保险丝、`mat_chemical` 化学剂、`mat_spring` 弹簧、`mat_tape` 胶带、`mat_screws` 螺丝、`mat_rubber` 橡胶、`mat_battery` 电池 |
| 贵重品 | 5 | `valuable_watch` 旧怀表、`valuable_badge` 铜徽章、`valuable_radio` 野外电台、`valuable_figure` 陶瓷摆件、`valuable_ration` 密封口粮 |
| 任务物 | 3 | `quest_clinic_ledger` 诊所账本、`quest_yard_keycard` 货场门卡、`quest_foreman_badge` 场主证章 |

第一版把护甲设计为角色固定护具和一条可消耗耐久，不设置护甲装备物品。`med_armor_patch` 恢复护甲耐久，避免新增装备槽、护甲模型和换装材质。

世界中只使用 11 个模型：4 个武器模型和 7 个类别代理模型（轻弹盒、霰弹盒、步枪弹盒、医疗包、材料包、贵重品盒、任务文件）。玩家靠图标区分背包中的具体物品，地面拾取用文字标明内容。该方案减少 19 个低价值世界模型和对应材质。

图标统一采用斜俯视 3/4 构图、透明背景、单一主光和 8 像素安全边距。物品状态变化通过 UI 数字和进度条表达，不为每个堆叠数量生成图片。

### 14.10 UI 图片、图标与字体清单

| 分组 | 数量 | ID/说明 |
|---|---:|---|
| 角色头像 | 6 | `portrait_player` + 5 个 `portrait_enemy_*` |
| 物品图标 | 30 | 与 30 个物品 ID 一一对应 |
| 状态/动作图标 | 10 | 生命、护甲、流血、超重、冲刺、换弹、治疗、搜索、锁定、警报 |
| 基地设施图标 | 3 | 仓库、工作台、补给柜 |
| 撤离图标 | 2 | 西门、排水涵洞 |
| 任务图标 | 3 | 教学、制作、精英 |
| 兴趣点缩略图 | 6 | 诊所、仓库、修车场、水塔、检查站、废料坑 |
| 准星和地图标记 | 8 | 矢量 SVG：默认、可命中、阻挡、超距、玩家、敌声、撤离、任务 |
| 背景/加载图 | 3 | 基地、出击、结算 |

面板、按钮、格子边框和进度条使用 Godot Theme + StyleBoxFlat，不生成整张 UI 皮肤。项目选择一套支持中文且允许随应用分发的字体，提交字体文件时同时提交许可证；标题和正文最多两个字重。

### 14.11 运行时特效 18 组

| 分组 | 数量 | ID |
|---|---:|---|
| 枪口 | 4 | `vfx_muzzle_pistol`、`vfx_muzzle_smg`、`vfx_muzzle_shotgun`、`vfx_muzzle_rifle` |
| 命中 | 5 | `vfx_hit_metal`、`vfx_hit_concrete`、`vfx_hit_dirt`、`vfx_hit_actor`、`vfx_hit_armor` |
| 玩法反馈 | 6 | `vfx_pickup`、`vfx_search`、`vfx_heal`、`vfx_bleed`、`vfx_extract`、`vfx_death` |
| 环境 | 3 | `vfx_dust`、`vfx_steam`、`vfx_sparks` |

每组使用一张 512×512 以内的粒子图集或简单网格。枪口和命中特效持续不超过 0.35 秒；搜索、医疗和撤离使用最多 24 个粒子。所有特效从对象池取得，不在战斗中加载纹理或创建材质。

### 14.12 音乐、环境声和音效清单

#### 14.12.1 背景音乐 3 条

| ID | 长度 | 结构 | 导入方式 |
|---|---:|---|---|
| `bgm_base_loop` | 90 秒 | 轻打击乐、旧收音机质感、低压力 | 44.1 kHz stereo OGG stream |
| `bgm_raid_explore_loop` | 120 秒 | 稀疏工业氛围、低频脉冲、无主旋律抢占 | 44.1 kHz stereo OGG stream |
| `bgm_raid_combat_layer` | 60 秒 | 与探索曲同 BPM 的鼓点和低音层 | 44.1 kHz stereo OGG stream |

音乐提示词必须包含 `instrumental, seamless loop, no vocals, no copyrighted melody, sparse arrangement, game background mix`。战斗层单独循环并按强度混入，避免为多个战斗状态制作整曲。

#### 14.12.2 环境循环 8 条

```text
amb_base_generator
amb_scrapyard_wind
amb_scrap_metal_creak
amb_clinic_drip
amb_warehouse_hum
amb_watertower_gust
amb_checkpoint_radio_noise
amb_drain_tunnel
```

每条 20–30 秒，可无缝循环。全局风声与最多两个区域循环同时播放；其余环境细节由短音效随机触发。

#### 14.12.3 短音效 85 个

| 分组 | 数量 | 明细 |
|---|---:|---|
| 枪械 | 17 | 4 把武器各 2 个射击变化、4 个换弹、4 个机械/装备声、1 个空仓声 |
| 脚步 | 16 | 金属、混凝土、泥土、木板各 4 个变化；冲刺复用并调节速度/音量 |
| 战斗反馈 | 10 | 角色命中 3、护甲命中 2、跳弹 3、近战 1、玩家受伤 1 |
| 敌人声音 | 15 | 5 类敌人各有警觉、受伤、死亡；仅使用非语言动物/动作声音 |
| 交互 | 18 | 5 类容器开/关 10、拾取 3、撤离开始/成功/失败 3、制作 1、治疗 1 |
| UI | 9 | 悬停、确认、返回、拒绝、移动物品、拆分、任务、警告、结算 |

文件命名按以下模式展开，序号必须从 `01` 连续递增：

```text
sfx_weapon_{pistol|smg|shotgun|rifle}_shot_{01..02}
sfx_weapon_{pistol|smg|shotgun|rifle}_reload
sfx_footstep_{metal|concrete|dirt|wood}_{01..04}
sfx_hit_{actor|armor|ricochet}_{01..N}
sfx_enemy_{rummager|gunner|guard|hound|foreman}_{alert|hurt|death}
sfx_container_{toolbox|medbox|locker|crate|elite}_{open|close}
sfx_ui_{hover|confirm|back|denied|move|split|task|warning|result}
```

同一动作的变化音先生成一条批准母版，再生成 2–4 个轻微差异版本。生成服务不得把背景音乐嵌入短音效。FFmpeg 报告峰值、响度、静音段和循环接缝；游戏内试听确认枪声、脚步与 UI 的相对音量。

### 14.13 生成提示词模板

#### 角色概念图

```text
Original small-animal wasteland scavenger character, [species and role],
low-poly game character concept, clear silhouette for isometric camera,
front side back turnaround, practical salvaged equipment, muted sand and rust palette,
plain neutral background, no text, no logo, no existing game character or costume.
```

#### 战场气氛图

```text
Original low-poly abandoned scrapyard battlefield for a 2.5D extraction shooter,
fixed high isometric view, readable paths and cover, warehouse water tower clinic and scrap pit,
muted dusty palette with teal safety accents, mobile-friendly simple geometry,
no characters in foreground, no text, no logo, no reference to an existing game map.
```

#### 3D 道具

```text
Original low-poly [prop], game-ready single object, clean silhouette,
one material, baked color variation, no thin floating pieces, no text, no logo,
target under [triangle budget] triangles, real-world scale [meters], GLB output.
```

#### 短音效

```text
[action and material], dry close game sound effect, fast readable transient,
no music, no voice, no background ambience, duration under [seconds],
designed for a lighthearted industrial wasteland game.
```

提示词模板放入 `assets/manifests/prompt_templates.yaml`。单项素材只补充角色、材质、动作和预算变量，避免不同批次出现互相冲突的风格描述。

### 14.14 运行时加载策略

- 游戏包中不包含三视图、气氛参考、生成历史和 rejected/draft 文件。
- 主菜单只加载主题、字体和主菜单图；进入基地后释放菜单背景。
- 出击加载界面加载 `raid_common` 和 `scrapyard` 依赖组，完成后释放加载图。
- 物品图标合成两个图集：常用装备/医疗一张，材料/任务物一张。背包不产生 30 个独立纹理加载请求。
- 地图只引用当前敌人原型的声音和动画；未出现在本局的精英资源不进入活动场景树。
- 音乐采用 stream；短音效按功能分组预载。远处兴趣点资源由 Godot 可见性范围和场景分组控制。
- 游戏运行时绝不调用 imagegen、Meshy 或 ElevenLabs。所有生成操作只发生在开发资产管线中。

### 14.15 素材制作批次

| 批次 | 内容 | 进入条件 | 完成条件 |
|---|---|---|---|
| A0 风格基准 | 玩家三视图、旧货场气氛图、12 色颜色表 | 设计确认 | 用户批准轮廓与色彩 |
| A1 灰盒替换 | 玩家、4 武器、5 容器、基础枪声/UI 声 | Gate A 通过 | 射击场帧率和辨识度通过 |
| A2 战场模块 | 95 个环境模块、地图图集、8 环境循环 | Gate B 通过 | 100 seed 地图与性能校验通过 |
| A3 敌人 | 5 个敌人、25 个共享动画、15 个敌人声音 | A2 通过 | AI 状态和屏幕辨识通过 |
| A4 UI/物品 | 30 物品图标、其余 HUD/任务/设施图标 | 库存规则冻结 | 16:10、16:9、4:3 可读性通过 |
| A5 音乐与特效 | 3 音乐、剩余音效、18 组 VFX | 核心战斗混音冻结 | 音频并发、粒子和内存预算通过 |
| A6 候选版 | 加载图、细节贴花、批准替换 | Gate C 通过 | 清单无 draft、构建预算通过 |

批次之间禁止提前大规模生成。若 A1 或 A2 让峰值帧时间增加超过 5%，先削减材质、透明层或场景实例，再进入下一批。

## 15. 测试策略

### 15.1 无插件测试运行器

第一版不依赖第三方测试插件。`tests/run_all.gd` 显式加载测试套件，支持断言计数，且 **零测试必须返回非零退出码**。

```bash
godot --headless --path . -s res://tests/run_all.gd
```

### 15.2 测试层次

- **单元：** 格子放置、堆叠、事务回滚、伤害、战利品种子、死亡保留、安全箱、结算幂等、存档迁移。
- **集成：** 容器只生成一次、开火扣弹/命中、AI 听声、撤离中断、场景切换、异常退出恢复。
- **内容：** ID 唯一、引用存在、数值范围、配方无负数、地图路径可达、资产状态。
- **体验：** 灰盒射击场、第一次出击、死亡后再出发、十局连续游玩。
- **性能：** 最重兴趣点、19 敌人交战、连续开火和背包 UI。

## 16. 分任务实施计划

每项任务都只提交该任务直接需要的文件。示例提交信息可以调整，但不要把多个大系统合并为一个不可审查提交。

### Task 1：项目骨架、渲染基线和测试运行器

**Files:**

- Create: `project.godot`
- Create: `scenes/bootstrap/bootstrap.tscn`
- Create: `src/app/bootstrap.gd`
- Create: `tests/run_all.gd`
- Create: `tests/support/test_context.gd`
- Create: `tests/unit/test_smoke.gd`
- Create: `.gitignore`

**Steps:**

1. 写一个失败 smoke test，要求测试运行器能发现并执行套件；确认零测试返回失败。
2. 运行 `godot --headless --path . -s res://tests/run_all.gd`，预期先失败。
3. 最小实现 bootstrap、Mobile renderer、16:10 拉伸策略、输入动作占位和测试上下文。
4. 重跑测试，预期至少 1 个测试通过且退出码为 0。
5. 运行 `godot --headless --editor --path . --quit-after 2`，预期无导入/解析错误。
6. Commit: `chore: bootstrap Godot project and test runner`

### Task 2：内容定义和启动校验

**Files:**

- Create: `src/content/item_definition.gd`
- Create: `src/content/weapon_definition.gd`
- Create: `src/content/enemy_definition.gd`
- Create: `src/content/loot_table_definition.gd`
- Create: `src/content/content_registry.gd`
- Create: `tests/unit/test_content_registry.gd`
- Create: `tools/content/validate_content.gd`

**Steps:**

1. 测试重复 ID、空 ID、非法堆叠、缺失弹药类型和不存在引用都会失败。
2. 运行测试并确认因类/校验器不存在而失败。
3. 实现最小 Resource 类和 `ContentRegistry.validate_all()`；只索引显式 content 目录。
4. 测试有效内容通过、每类无内容在 release 模式失败。
5. 运行 `godot --headless --path . -s res://tools/content/validate_content.gd -- --release`。
6. Commit: `feat: add validated content definitions`

### Task 3：输入抽象、角色移动和镜头

**Files:**

- Create: `src/authority/player_intent.gd`
- Create: `src/gameplay/characters/player_input_source.gd`
- Create: `src/gameplay/characters/player_motor.gd`
- Create: `src/gameplay/characters/isometric_camera.gd`
- Create: `scenes/characters/player/player.tscn`
- Create: `scenes/testbeds/movement_range.tscn`
- Create: `tests/unit/test_player_intent.gd`

**Steps:**

1. 测试输入归一化、冲刺互斥和禁用输入时产生零意图。
2. 先运行失败测试。
3. 实现输入源只构造 `PlayerIntent`，motor 在物理帧消费有效意图；鼠标射线求地面瞄准点。
4. 添加固定正交镜头、跟随与瞄准偏移；不做镜头旋转。
5. 手工验证八方向移动速度一致、准星与角色朝向一致、窗口缩放不改变瞄准方向。
6. Commit: `feat: add intent-driven movement and isometric camera`

### Task 4：本地权威和灰盒射击

**Files:**

- Create: `src/authority/raid_authority.gd`
- Create: `src/authority/local_raid_authority.gd`
- Create: `src/combat/weapon_runtime.gd`
- Create: `src/combat/fire_solution.gd`
- Create: `src/combat/hit_scan_service.gd`
- Create: `tests/unit/test_weapon_runtime.gd`
- Create: `tests/integration/test_fire_flow.gd`

**Steps:**

1. 测试空弹不能射击、射速限制、散布恢复、换弹只补到弹匣上限。
2. 测试表现层请求开火后，由权威端扣弹并产生一次命中事件。
3. 运行并确认测试失败。
4. 实现四把灰盒武器的共同射线流程，不增加附件或弹道系统。
5. 在 movement range 中加入靶子，手工验证单发、连发、换弹和遮挡。
6. Commit: `feat: implement authoritative graybox gunplay`

### Task 5：生命、护甲、流血和死亡

**Files:**

- Create: `src/combat/health_state.gd`
- Create: `src/combat/damage_service.gd`
- Create: `src/combat/status_effect_service.gd`
- Create: `tests/unit/test_damage_service.gd`
- Create: `tests/unit/test_status_effects.gd`

**Steps:**

1. 测试护甲吸收、过量伤害、生命不低于零、死亡只触发一次、绷带解除流血。
2. 运行失败测试。
3. 实现纯领域状态和服务，再把角色/靶子表现订阅结果事件。
4. 验证死亡后输入、射击、拾取和撤离请求都被权威端拒绝。
5. Commit: `feat: add shared damage and death rules`

### Task 6：格子库存和事务

**Files:**

- Create: `src/domain/inventory/item_instance.gd`
- Create: `src/domain/inventory/grid_inventory.gd`
- Create: `src/domain/inventory/inventory_request.gd`
- Create: `src/domain/inventory/inventory_transaction.gd`
- Create: `tests/unit/test_grid_inventory.gd`
- Create: `tests/unit/test_inventory_transaction.gd`

**Steps:**

1. 测试边界、重叠、堆叠、拆分、跨库存移动、重量软/硬上限和失败回滚。
2. 加入同一 `instance_id` 不能存在于两个库存的断言。
3. 运行失败测试后实现最小数据结构；不做旋转和自动整理。
4. 运行 1000 次随机合法/非法事务属性测试，确认物品总数守恒。
5. Commit: `feat: add transactional grid inventory`

### Task 7：搜索容器和带种子战利品

**Files:**

- Create: `src/domain/loot/loot_roll_service.gd`
- Create: `src/gameplay/interaction/interactable.gd`
- Create: `src/gameplay/interaction/searchable_container.gd`
- Create: `scenes/interactables/searchable_container.tscn`
- Create: `tests/unit/test_loot_roll_service.gd`
- Create: `tests/integration/test_searchable_container.gd`

**Steps:**

1. 测试同 seed/spawn/table 结果一致、不同 spawn 派生不同结果、无效表失败。
2. 测试容器首次打开后不再重抽，超距离和冲刺时不能搜索。
3. 运行失败测试后实现最小交互和容器 UI 数据接口。
4. 手工验证高亮、搜索进度、关闭重开和背包已满反馈。
5. Commit: `feat: add searchable seeded loot containers`

### Task 8：敌人感知和状态机

**Files:**

- Create: `src/gameplay/ai/noise_event.gd`
- Create: `src/gameplay/ai/perception_sensor.gd`
- Create: `src/gameplay/ai/enemy_brain.gd`
- Create: `src/gameplay/ai/cover_point.gd`
- Create: `scenes/characters/enemies/enemy_base.tscn`
- Create: `tests/unit/test_enemy_state_machine.gd`
- Create: `tests/integration/test_enemy_perception.gd`

**Steps:**

1. 测试视觉被墙遮挡、噪声半径、最后已知位置、搜索超时返回和死亡终态。
2. 运行失败测试。
3. 实现状态机与分批感知更新，先用 NavigationAgent3D 追踪，不做行为树。
4. 添加手枪敌人，再用数据派生其余原型；精英只增加护甲、霰弹枪和呼叫噪声。
5. 手工验证制造声音可引开守卫，失去视野不会永久精确追踪。
6. Commit: `feat: add perception-driven enemy AI`

### Task 9：单局状态、撤离和幂等结算

**Files:**

- Create: `src/domain/raid/raid_state.gd`
- Create: `src/domain/raid/raid_result.gd`
- Create: `src/domain/raid/raid_settlement_service.gd`
- Create: `src/gameplay/interaction/extraction_zone.gd`
- Create: `tests/unit/test_raid_state.gd`
- Create: `tests/unit/test_raid_settlement.gd`
- Create: `tests/integration/test_extraction_zone.gd`

**Steps:**

1. 测试非法状态转换、撤离离开取消、条件物缺失、超时和终态不可逆。
2. 测试同一 `settlement_id` 重放不会再次加物品，死亡仅保留安全箱。
3. 运行失败测试并实现最小状态与结算服务。
4. 用 20 次模拟单局检查实例 ID 唯一和库存守恒。
5. Commit: `feat: add extraction and idempotent raid settlement`

### Task 10：基地仓库、工作台和防破产补给

**Files:**

- Create: `scenes/base/base.tscn`
- Create: `src/gameplay/base/stash_station.gd`
- Create: `src/gameplay/base/workbench_station.gd`
- Create: `src/gameplay/base/supply_station.gd`
- Create: `src/domain/inventory/crafting_service.gd`
- Create: `tests/unit/test_crafting_service.gd`
- Create: `tests/unit/test_supply_claim.gd`

**Steps:**

1. 测试配方原子扣除/产出、材料不足回滚、工作台等级、补给不可重复刷取。
2. 运行失败测试后实现三个设施，不增加基地建造模式。
3. 连接出击装备栏，禁止不完整/超重装备确认出击。
4. 手工完成死亡→补领→再次出击路径。
5. Commit: `feat: add minimal base progression loop`

### Task 11：旧货场灰盒和地图构建工具

**Files:**

- Create: `content/maps/scrapyard_layout.json`
- Create: `tools/map/build_scrapyard.gd`
- Create: `tools/map/validate_map.gd`
- Create: `scenes/maps/scrapyard/scrapyard.tscn`
- Create: `tests/integration/test_scrapyard_paths.gd`

**Steps:**

1. 先写出生点到两个撤离点的路径校验，空地图必须失败。
2. 手工搭建固定地形、六个兴趣点和主路径，再添加布景插槽。
3. 实现 seed 只控制非阻断布景、敌人/容器标记，不修改主结构。
4. 对 100 个 seed 运行导航、重叠、预算和资源引用校验。
5. 手工完成从三个出生区到撤离的路线测试。
6. Commit: `feat: build validated scrapyard graybox`

### Task 12：HUD、背包、结算和辅助反馈

**Files:**

- Create: `scenes/ui/hud.tscn`
- Create: `scenes/ui/inventory_screen.tscn`
- Create: `scenes/ui/raid_result_screen.tscn`
- Create: `src/ui/hud_presenter.gd`
- Create: `src/ui/inventory_presenter.gd`
- Create: `src/ui/audio_direction_indicator.gd`
- Create: `tests/integration/test_inventory_presenter.gd`

**Steps:**

1. 测试 presenter 只能提交事务请求，不能直接修改库存。
2. 实现 HUD 最小字段和背包拖拽；背包打开时本地单机暂停。
3. 添加受击方向和敏锐听觉方向弧，确保不只依赖颜色。
4. 在 16:10、16:9、4:3 窗口比例检查无关键控件裁切。
5. 用键盘完成全部背包基本操作，避免只支持精确鼠标拖拽。
6. Commit: `feat: add raid HUD inventory and result UI`

### Task 13：版本化存档、设置和未完成单局恢复

**Files:**

- Create: `src/domain/save/profile_save.gd`
- Create: `src/domain/save/save_migrator.gd`
- Create: `src/platform/save_repository.gd`
- Create: `src/domain/save/raid_snapshot.gd`
- Create: `tests/unit/test_save_migration.gd`
- Create: `tests/integration/test_atomic_save.gd`

**Steps:**

1. 测试原子写入、损坏主档恢复 backup、未知未来版本拒绝、上一版本迁移。
2. 测试未完成单局可恢复或按放弃结算，不能免费归还风险物品。
3. 运行失败测试后实现 JSON profile 与 ConfigFile settings。
4. 模拟写入中断，确认正式档仍可读取；错误必须显示给用户。
5. Commit: `feat: add versioned local saves and raid recovery`

### Task 14：资产生成清单和自动化适配器

**Files:**

- Create: `assets/manifests/asset_manifest.yaml`
- Create: `assets/manifests/asset_budget.yaml`
- Create: `assets/manifests/prompt_templates.yaml`
- Create: `tools/assets/pipeline.py`
- Create: `tools/assets/providers/meshy.py`
- Create: `tools/assets/providers/eleven_sfx.py`
- Create: `tools/assets/providers/eleven_music.py`
- Create: `tools/assets/providers/codex_imagegen.py`
- Create: `tools/assets/audio/postprocess.sh`
- Create: `tools/assets/blender/postprocess.py`
- Create: `tests/tools/test_asset_manifest.py`
- Create: `tests/tools/test_asset_budget.py`

**Steps:**

1. 写清单 schema 测试：重复 ID、未知状态、空授权、draft 被 release 引用、素材 ID 不在本设计清单中都必须失败。
2. 写预算测试：超尺寸图片、超三角面/材质模型、超采样率音频、缺失 LOD 和超大文件必须失败。
3. 实现 `plan` 和 `validate`，先不调用任何付费 API；`plan --kind all` 必须列出本设计中全部图片、模型、动画、VFX 和音频 ID。
4. 每个远程适配器使用环境变量，加入 dry-run、额度提示、最多两次重试和 job 记录。
5. 为 1 个道具、1 个音效、1 条音乐和 1 张头像完成端到端试运行；未配置密钥时输出明确 blocked，而不是假成功。
6. 运行后处理并人工审批，再移动到 approved；记录源文件哈希、游戏内截图和预算报告。
7. Commit: `feat: add auditable asset generation pipeline`

### Task 15：内容填充、音频和首次体验

**Files:**

- Create: `content/items/*.tres`
- Create: `content/weapons/*.tres`
- Create: `content/enemies/*.tres`
- Create: `content/loot_tables/*.tres`
- Create: `content/recipes/*.tres`
- Create: `src/gameplay/tutorial/tutorial_flow.gd`
- Modify: approved scenes and audio references only after manifest approval

**Steps:**

1. 先用灰盒资产填满 4 武器、5 敌人、固定 30 物品、5 容器和 6 配方，运行内容校验。
2. 完成三条教学任务，只提示当前操作，不做长文本弹窗。
3. 按 A0–A6 顺序生成和替换素材；A0 风格基准未经用户批准时停止生成后续正式资产。
4. 每批替换后运行导入、内容、素材预算、性能和场景引用测试；峰值帧时间增加超过 5% 时停止下一批。
5. 验证 71 张运行时图片、6 个角色基础模型、95 个环境模块、25 个动画、18 组 VFX、3 条音乐、8 条环境循环和 85 个短音效都能追溯到清单项。
6. 进行 10 局内部测试，记录撤离率、死亡原因、平均背包价值、弹药消耗和卡点。
7. 只调整能被测试记录支持的数值。
8. Commit: `feat: complete vertical slice content pass`

### Task 16：性能、Mac 导出和发布候选验收

**Files:**

- Create: `export_presets.cfg`
- Create: `tools/performance/run_benchmark.gd`
- Create: `tools/performance/verify_budget.gd`
- Create: `scripts/verify_v1.sh`
- Create: `docs/qa/mac-v1-checklist.md`
- Create: `build/.gitkeep`

**Steps:**

1. 建立最重战斗基准场景，记录平均/1% low、CPU/GPU 帧时间、对象数、三角面、绘制调用、贴图、音频和进程内存。
2. 优化只针对测得瓶颈；每次改动前后记录数据。
3. 运行全部测试、内容校验、素材预算校验、100-seed 地图校验和 20 局状态模拟。
4. 运行 `godot --headless --editor --path . --quit-after 2`，确认资源导入无错误。
5. 运行 `python3 tools/assets/pipeline.py validate --release`，确认清单无 draft/rejected、授权缺口或超预算素材。
6. 运行 `godot --headless --path . -s res://tools/performance/run_benchmark.gd -- --report build/reports/performance.json`，超出第 13 节峰值预算必须失败。
7. 运行 `godot --headless --path . --export-debug "macOS" build/mac/shihuang-squad.zip`。
8. 在断网环境测试新档、旧档迁移、暂停退出、未完成单局恢复、成功撤离、死亡和再次出击。
9. 本地体验包可使用 ad-hoc 签名；对外分发前按 Apple 要求完成 Developer ID 签名和 notarization。
10. 完成清单并由人工确认第一阶段门槛。
11. Commit: `build: prepare mac vertical slice release candidate`

## 17. 阶段门与返工规则

### Gate A：灰盒射击场

完成 Task 1–5 后再评审。若移动、瞄准、命中反馈或敌人受击不好玩，停止库存和正式资源扩张，先修手感。

### Gate B：完整无美术循环

完成 Task 6–11 后评审。必须能用灰盒完成一局并正确结算。若循环不成立，不批量生成 3D、音乐和音效。

### Gate C：内容与体验

完成 Task 12–15 后评审。新玩家必须能独立完成第一次出击，资源风格一致、信息清晰。

### Gate D：Mac 候选版

Task 16 全部通过后才宣布第一阶段完成。测试命令启动成功但零测试、只在编辑器可运行、资产清单未批准或性能报告超过峰值预算，都不算完成。

## 18. 开发期间不得悄悄改变的规则

- 不把第一版改成完整随机地图。
- 不因联网未来需求提前实现网络同步。
- 不把武器、物品和敌人数量扩到内容预算之外。
- 不让 UI 或场景脚本绕开库存事务和结算服务。
- 不将 AI 生成草稿直接放入正式场景。
- 不用增加独立材质、透明层和高模来掩盖造型问题。
- 不允许单项素材或素材批次绕过第 13 节性能预算。
- 不把付费 API 未配置、任务排队或生成失败报告为“资产已生成”。
- 不在没有新测试证据时扩工期承诺或宣布性能达标。

## 19. 开发准备复核（2026-07-20）

- [x] 用户审核并确认本详细设计范围与阶段实施方向。
- [x] Git 仓库和 `main` 分支已建立。
- [x] `godot --version` 已确认是 `4.7.1.stable`。
- [ ] Blender 命令行工具未作为当前公开源码运行依赖验证；只有重新执行 3D 后处理时需要。
- [x] FFmpeg 已安装并用于音频管线。
- [x] 当前运行时素材不依赖 Meshy 或 ElevenLabs 密钥；远程适配器仍只从环境变量读取密钥。
- [x] 视觉基准、正式素材和许可字段已进入 `assets/manifests/asset_manifest.yaml`。
- [x] Task 1–15 的核心系统与内容已进入仓库；最终状态以顶部“实现状态”和各验收记录为准。
- [ ] Task 16 的性能、导出、签名公证和离线发行包验收仍待完成。
