# 战斗反馈与诊所入口验收记录

## 交付内容

- 玩家射击显示青白色轨迹，敌方射击显示红橙色轨迹；射线未命中时仍显示至有效距离或场景碰撞点。
- 玩家权威命中触发准星命中标记，敌方开火触发 `INCOMING FIRE` 和方向箭头，实际受伤另外显示红色伤害反馈。
- 诊所外部门口新增绿色十字、地面圆环、前向箭头、点光源和“诊所入口 · E 进入”文字。
- 入口信标挂在真实 `ClinicExteriorPortal` 下，视觉位置、交互距离和场景切换点使用同一个门口原点。

## 运行时证据

- 截图：`assets/generated/approved/review/combat_readability_runtime.png`
- 机器审计：`assets/generated/approved/review/combat_readability_audit.json`
- Godot：`4.7.1-stable (official)`

审计结果确认玩家轨迹、敌方轨迹、命中标记、来袭提示、伤害闪烁和诊所信标均在真实旧货场实例中可见；`failures` 为空，入口对齐为 `true`。

## 验证命令

```bash
godot --headless --path . --script res://tests/run_all.gd
godot --headless --path . --script res://tools/testing/audit_combat_readability.gd
godot --headless --path . --script res://tools/testing/verify_click_combat.gd
godot --headless --path . --script res://tools/testing/audit_movement_shooting_ai.gd
godot --headless --path . --script res://tools/testing/audit_clinic_interior.gd
```
