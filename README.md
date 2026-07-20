# 荒原小队

《荒原小队》是一个用 Godot 4.7.1 制作的 Mac 单机 2.5D 搜打撤垂直切片。玩家在旧货场搜索物资、处理敌人威胁，并在倒计时结束前撤离。仓库中的角色、场景、UI、特效、音乐和音效均随项目提供，不依赖联网下载。

![旧货场战斗与诊所入口](assets/generated/approved/review/combat_readability_runtime.png)

> 当前仓库是可运行、可继续开发的源码快照，不是已签名公证的 macOS 发行包。详细设计中的 Gate D（性能基准、导出包、断网回归和人工连续游玩）尚未全部完成。

## 当前内容

- 一张完整旧货场地图，包含诊所、仓库、修车场、水塔、检查站、废料坑和两种撤离路径。
- 玩家和 5 类敌人的八方向立绘；移动、冲刺、开火、换弹、近战、受击和死亡有独立动作状态。
- WASD 与左键点击地面两套移动方式；左键点击敌人走真实射线、弹药、散布、伤害和命中反馈链路。
- 4 类武器、30 个物品、5 张战利品表、6 个配方、格子背包、搜索和结算规则。
- 敌人巡逻、感知、追击、距离控制、攻击、搜索和返回巡逻的状态机。
- 可进入的诊所：入口信标、开门、屋顶隐藏、室内导航、室内搜刮和进出场景切换。
- 玩家与敌方射击轨迹、枪口反馈、命中标记、来袭提示和受击方向提示。
- 3 条音乐循环、环境声、武器/交互/UI 音效，以及可审计的正式素材清单。

素材清单目前收录 326 项已批准资源，其中 324 项进入运行时发布集合；每项都记录来源、哈希、授权依据和可再分发状态，详见 [asset_manifest.yaml](assets/manifests/asset_manifest.yaml)。

## 操作

| 操作 | 按键 |
|---|---|
| 方向移动 | W / A / S / D |
| 移动到目标位置 | 左键点击地面 |
| 射击目标 | 左键点击敌人 |
| 精确瞄准 | 按住鼠标右键 |
| 冲刺 | 按住 Shift |
| 换弹 | R |
| 进入诊所 / 搜索 | E（搜索容器时按住） |
| 切换武器 | 1 / 2 / 3 / 4 |
| 背包 | Tab |

键盘方向输入会取消当前点击移动目标。诊所入口位于地图中部绿色十字建筑的门前，地面有绿色圆环、箭头和“诊所入口 · E 进入”提示。

## 运行

要求：macOS、Godot 4.7.1 Standard。项目使用 Mobile renderer，不需要额外 Godot 插件。

```bash
git clone https://github.com/mclarty-openclaw/3jiaozhou.git
cd 3jiaozhou
godot --editor --path .
```

也可以在 Godot Project Manager 中导入根目录的 `project.godot`。按 F5 或执行 `godot --path .` 即可从旧货场场景开始。

## 验证

```bash
godot --headless --editor --quit --path .
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tools/testing/verify_click_combat.gd
godot --headless --path . --script res://tools/testing/audit_movement_shooting_ai.gd
godot --headless --path . --script res://tools/testing/audit_actor_actions.gd
godot --headless --path . --script res://tools/testing/audit_clinic_interior.gd
godot --headless --path . --script res://tools/testing/audit_combat_readability.gd
godot --headless --path . --script res://tools/content/validate_content.gd -- --release
python3 tools/assets/pipeline.py validate --release
python3 -m unittest discover -s tests/tools -p 'test_*.py'
```

最新验证结果记录在 [公开仓库发布记录](docs/reviews/2026-07-20-public-repository-release.md)。

## 目录

| 路径 | 内容 |
|---|---|
| `scenes/` | 启动、战场、角色、室内、UI 和特效场景 |
| `src/` | 输入、角色、战斗、AI、库存、结算、存档和 UI 代码 |
| `content/` | 武器、敌人、物品、配方、战利品表和地图数据 |
| `assets/generated/approved/` | 已批准并接入运行时的全套素材 |
| `assets/manifests/` | 素材来源、预算和风格清单 |
| `tests/` | GDScript 单元/集成测试与 Python 工具测试 |
| `tools/` | 内容、地图、素材和运行时专项审计工具 |
| `docs/plans/` | 产品路线、详细设计和各功能实施计划 |
| `docs/reviews/` | 运行时截图、量化审计与验收记录 |

核心文档：

- [整体产品路线](docs/plans/2026-07-17-extraction-shooter-roadmap.md)
- [Mac 单机 V1 详细设计](docs/plans/2026-07-17-mac-singleplayer-v1-detailed-design.md)
- [诊所室内验收](docs/reviews/2026-07-18-clinic-interior-evidence.md)
- [动作、射击与敌人 AI 复查](docs/reviews/2026-07-18-movement-shooting-ai-audit.md)
- [战斗反馈与诊所入口验收](docs/reviews/2026-07-20-combat-readability-evidence.md)

## 素材与许可

项目素材由 Codex ImageGen、Godot 程序生成、本地 SVG、本地音频合成和 Godot 动画/VFX 管线制作。具体生成方式和审核记录以素材清单为准。

本仓库目前没有附加开源许可证。代码、文档与素材公开可见，但不因此自动获得复制、修改或再发布授权；除法律另有规定外保留全部权利。
