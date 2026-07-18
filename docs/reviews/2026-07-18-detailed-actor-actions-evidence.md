# 角色细致动作验收记录

## 交付范围

- 9 套可玩/敌方角色外观，8 个朝向，每方向新增 `walk_1`、`walk_2`、`action`、`reload`，合计 288 张运行时透明动作帧。
- 移动循环使用 `站立 → 跨步 1 → 站立 → 跨步 2`；走路 8 FPS、冲刺 12 FPS。
- 玩家权威开火、换弹和敌方权威开火、换弹、近战会切换动作帧；受击高优先级覆盖，死亡锁定侧倒状态。
- 36 张 ImageGen 动作源图、生成任务编号、运行时输出哈希和尺寸写入 `assets/generated/approved/remaster/provenance.json`。

## 运行时证据

- 截图：`assets/generated/approved/review/actor_actions_runtime.png`
- 动作采样：`assets/generated/approved/review/actor_actions_audit.json`
- 移动/射击/AI：`assets/generated/approved/review/movement_shooting_ai_audit.json`

动作采样确认：

- 玩家连续移动依次命中 `walk_1`、站立、`walk_2`、站立四个可见路径。
- 玩家开火消耗 1 发弹药并显示后坐帧，换弹显示独立手部动作帧。
- 远程敌人开火和空仓换弹显示对应动作帧。
- 猎犬近战按扑咬起手、咬合跟进两阶段播放，受击和死亡优先级正确。

## 平滑、射击和 AI 复核

- 60 Hz WASD 步长抖动 `2.38e-7`，点击移动步长抖动 `1.86e-7`，点击到达误差 `0.221 m`。
- 18–26 m 精确瞄准下手枪、冲锋枪、霰弹枪、步枪采样命中率均为 `1.0`；点击敌人上半身能够选中、消耗弹药并造成伤害。
- 5 类敌人均能进入交战、造成伤害、掩体后丢失目标并返回巡逻；敌人物理循环每帧只有一次移动结算和一次武器时钟推进。

## 验证命令

```text
godot --headless --editor --quit --path .
godot --headless --path . --script res://tests/run_all.gd
python3 -m unittest discover -s tests/tools -p 'test_*.py' -q
godot --headless --path . --script res://tools/testing/audit_actor_actions.gd
godot --headless --path . --script res://tools/testing/audit_movement_shooting_ai.gd
godot --headless --path . --script res://tools/testing/verify_click_combat.gd
godot --headless --path . --script res://tools/testing/run_first_sortie_simulation.gd
godot --headless --path . --script res://tools/content/validate_content.gd -- --release
python3 tools/assets/pipeline.py validate --manifest assets/manifests/asset_manifest.yaml --release
```

最终结果：Godot 27 个套件 7968 个断言通过；Python 37 项测试通过；动作、移动/射击/AI、点击战斗、内容和 325 项素材清单校验通过。首次出击 10 次全部完成模拟流程，其中 8 次撤离、2 次战斗死亡，用于保留实际失败风险而非强制全胜。
