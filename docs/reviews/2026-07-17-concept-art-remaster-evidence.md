# 概念原画驱动 2.5D 重制验收证据

## 结果

本轮将旧货场从程序占位体升级为与批准概念图同一视觉语言的可玩 2.5D 场景，同时保留已有移动、点击寻路、战斗、搜索、撤离和存档逻辑。

## 视觉资产

- 1 张 1536×1024 旧货场地表图：车辙、油污、碎石、废金属和环形道路均为可辨识细节。
- 6 个独立地标：旧仓库、诊所、拆车车库、水塔、检查站、废铁坑。
- 12 个独立环境道具：残车、板条箱、油桶轮胎、铁丝网、发电机、场灯、管阀、枯灌木、路障、废铁堆、岗亭、工具车。
- 4 个灰尾武器姿态：手枪、冲锋枪、霰弹枪、步枪。
- 5 个敌人原型：拾荒浣熊、枪手胡狼、重甲野猪、猎犬、工头蜜獾。
- 运行时截图：`assets/generated/approved/review/scrapyard_remaster_runtime.png`。
- 全图关系截图：`assets/generated/approved/review/remaster_overview.png`。

源图由内置 ImageGen 生成，执行了网格裁切、绿幕软抠图、去绿边、透明边距和 Godot 导入。任务 ID 与派生方式记录在 `assets/generated/approved/remaster/provenance.json`。

## 音乐资产

- 基地曲：90 秒，80 BPM，多层氛围垫底、低音、拨弦旋律、金属打击和立体声环境层。
- 探索曲：120 秒，88 BPM，分段密度变化、脉冲低音、拨弦音型、框鼓与废铁场打击音色。
- 战斗叠加层：60 秒，112 BPM，八分音符低音动机、重鼓、金属军鼓、铜管型合成层与加速段落。
- 三曲均为本项目确定性代码合成的原创内容；44.1 kHz、双声道，来源与种子记录在 `assets/generated/approved/remaster/music_provenance.json`。

## 运行时集成

- 地表和地标由 `scenes/visual/remaster_environment.tscn` 呈现。
- 旧几何继续承担碰撞和导航，但其占位网格被隐藏；种子障碍物在原碰撞位置挂接对应高清道具。
- 玩家和敌人使用面向相机的高清角色图，保留武器切换、移动浮动、受击闪白与死亡倾倒反馈。
- 镜头扩展到 18 米正交视野，使地标、道路、角色与敌人同时进入战术画面。

## 验证命令

```bash
python3 tests/tools/test_remaster_quality.py -v
python3 tests/tools/test_generated_asset_suite.py -v
godot --headless --path . --script res://tests/run_all.gd
godot --path . --script res://tools/testing/capture_scrapyard_review.gd -- res://assets/generated/approved/review/scrapyard_remaster_runtime.png
```
