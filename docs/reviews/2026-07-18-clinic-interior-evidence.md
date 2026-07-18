# 废弃诊所室内系统验收证据

## 交付闭环

- 开门：室外、室内各有独立门轴动画和物理阻挡；按 E 触发，切换时玩家输入锁定。
- 屋顶隐藏：开门阶段诊所外观淡出，进入后室外层与导航整体关闭；离开时恢复。
- 室内导航：玩家左键点击改由 `NavigationAgent3D` 沿导航路径移动；无导航图的测试场景自动回退到直线移动。
- 室内搜刮：医疗箱、储物柜、应急物资箱三个唯一搜刮点，沿用正式 loot table，同一局不会重复产出。
- 场景切换：诊所作为独立 `PackedScene` 加载，进出保留生命、护甲、弹药、背包和 Raid 计时；室内时室外敌人暂停，离开后恢复。
- 终局保护：切换途中死亡或 Raid 终局会中止切换，玩家不会被错误重新激活。

## 正式美术

- 室内地面与陈设：`assets/generated/approved/interiors/clinic/clinic_interior_floor.png`
- 运行时截图：`assets/generated/approved/review/clinic_interior_runtime.png`
- ImageGen 任务：`exec-fb5308c6-26b7-4999-8467-0796d0949f47`
- 资源清单：324 个 release assets；总清单 326 个（含参考资源）。

## 专项审计

`assets/generated/approved/review/clinic_interior_audit.json`：

- 实际 E 键完成进出往返；
- 门旋转 `-1.456 rad`；
- 导航路径 9 个点；
- 三个搜刮点，专项样本转移 3 组物资；
- Raid 连续性、屋顶隐藏、敌人暂停/恢复全部为 `true`。

## 最终验证

```text
Godot 4.7.1 editor import: PASS, no parse error
Godot suites: PASS, 8002 assertions across 28 suites
Clinic interior audit: PASS
Click combat: PASS
Movement / shooting / enemy AI audit: PASS
Actor action audit: PASS
Content release validation: PASS, 30 items / 4 weapons / 5 enemies / 5 loot tables / 6 recipes
Asset manifest: PASS, 326 assets
Python tools: PASS, 38 tests in 106.117s
git diff --check: PASS
```

命令：

```bash
godot --headless --editor --quit --path .
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tools/testing/audit_clinic_interior.gd
godot --headless --path . --script res://tools/testing/verify_click_combat.gd
godot --headless --path . --script res://tools/testing/audit_movement_shooting_ai.gd
godot --headless --path . --script res://tools/testing/audit_actor_actions.gd
godot --headless --path . --script res://tools/content/validate_content.gd -- --release
python3 tools/assets/pipeline.py validate --release
python3 -m unittest discover -s tests/tools -p 'test_*.py'
```
