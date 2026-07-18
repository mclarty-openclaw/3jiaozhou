# 角色细致动作设计

## 目标

把当前八方向单帧角色表现升级为真正切换贴图帧的动作系统。玩家和敌人都必须在可见的 `RemasterSprite` 上表现移动、冲刺、开火/近战、换弹、受击和死亡；现有 3D 动画继续作为底层兼容层，但不能再承担玩家实际看到的动作。

## 第一版动作集

| 状态 | 可见表现 | 优先级 |
| --- | --- | --- |
| idle | 当前八方向站立帧，轻微呼吸 | 0 |
| walk | `neutral → stride_a → neutral → stride_b` 循环 | 1 |
| run | 同一组真实步态帧，提高帧率和步幅反馈 | 1 |
| fire | 八方向开火后坐动作帧，短促回到站立帧 | 3 |
| melee | 八方向挥击/扑咬动作帧 | 3 |
| reload | 八方向换弹动作帧，锁定到权威换弹完成 | 3 |
| hit | 八方向受击动作帧叠加红色闪烁后恢复 | 4 |
| death | 保持当前方向并侧倒，锁定死亡姿态 | 5 |

动作优先级保证受击和死亡不会被移动覆盖，开火/换弹期间仍可保留移动输入，但可见角色使用战斗动作。

## 素材契约

- 角色键：4 套玩家武器姿态和 5 类敌人，共 9 套。
- 方向：`north/northeast/east/southeast/south/southwest/west/northwest`。
- 每方向新增 `walk_1`、`walk_2`、`action`、`reload` 四张透明 PNG；不适用换弹的近战单位用 `reload` 存放第二攻击阶段。
- 运行时路径：`assets/generated/approved/remaster/characters/actions/<actor>/<direction>_<frame>.png`。
- 所有帧保持同一角色身份、装备、相机、比例和透明边距；缺帧时回退到已有方向站立帧，不显示占位物。

## 运行时接口

`ActorSpritePresenter` 负责方向、动作优先级、帧时间和纹理缓存：

- `set_motion_state(moving, sprinting)`
- `play_action(action, duration)`
- `animation_frame_path(action, frame)` 供测试和运行时使用
- `visible_animation_state()` / `visible_frame_path()` 供自动验收采样

`PlayerMotor` 在移动、权威开火、权威换弹、受击和死亡结果处触发动作；`EnemyBrain` 在寻路、权威射击/换弹、近战、受击和死亡处触发同一接口。

## 验收

1. 9 套角色、8 个方向都存在且可导入真实移动与动作帧。
2. 连续移动采样能观察到至少 3 张不同纹理路径，停止后回到对应方向站立帧。
3. 玩家开火和换弹、远程敌人开火和换弹、近战敌人攻击均切换动作帧。
4. 敌人每物理帧只调用一次 `move_and_slide()`，移动无双步抖动。
5. 全量 Godot、Python、点击射击、移动/射击/AI 审计与首次出击模拟全部通过。
