# 八方向角色与点击射击验收证据

## 交付范围

- 玩家：手枪、冲锋枪、霰弹枪、步枪四套八方向立绘，共 32 张。
- 敌人：拾荒者、枪手、守卫、猎犬、工头五套八方向立绘，共 40 张。
- 运行时按相机屏幕方向选择北、东北、东、东南、南、西南、西、西北素材。
- 敌人正式立绘新增独立点击命中代理，不改变移动、导航或近战实体碰撞。

## 素材来源与派生

素材由 Codex 内置 ImageGen 生成。每套提示词要求保留批准角色身份、装备、配色、低多边形质感与武器，并生成严格 4×2 的 N、NE、E、SE / S、SW、W、NW 绿幕图集。随后执行网格裁切、绿幕软抠图、去绿边、透明边距和 Godot 导入。

| 角色套装 | ImageGen 任务 ID | 源图 SHA-256 |
|---|---|---|
| player_pistol | `exec-21005960-23fd-433b-a252-b9ce79b27d81` | `3dc0bda06dc0eb2ab4cd3a6e26ccf5e33618460e0075e2ccb9eec5a85bfa33d8` |
| player_smg | `exec-61bbd56e-9925-41b8-93aa-5bbe3d821e43` | `856cd3f29cbb6eaf6d7adea6fc35bbdcd79cb076c9ea7163d0e04a210080b0bf` |
| player_shotgun | `exec-1ec17e15-5964-4c87-b6c2-7e01abe4dc8d` | `2c161325356b1bf1b66c96c42142efe3345b7219ad08ed4ad1360282eec75bfc` |
| player_rifle | `exec-8bc8c43d-06d4-4a11-a874-87d6b3cb37e2` | `8fe10fc95836d5f28e5100783135b8572f6fc8d75ae708e26bfa2bc364b6c98f` |
| enemy_rummager | `exec-f72594d5-83a8-401e-b54f-5730fdbdaa39` | `4d34e0336285c20d3d3ce62fa4e735db24f6e6f2361807a7bfe6d7681f712bba` |
| enemy_gunner | `exec-71fbf0c4-3fa6-4bf1-a509-a4d8ce384f72` | `1c4ddaf489a65330ca623ca98970450aa49b3b27831eed5618b2a04caccf1844` |
| enemy_guard | `exec-7d682a8e-e55f-4c60-8eb9-0b4e83fbb904` | `b2f66821661b465912228fd26479be32908802e5c69a61a6c352af2ff5c930fe` |
| enemy_hound | `exec-d7cea6f1-f203-476c-8515-64b53070fc3a` | `1bdc9fa9312829eea37bc4da1319b221e7733bea3cb8b460ea20ec1eea3429fd` |
| enemy_foreman | `exec-484e48d5-cca2-4876-97e3-e5bea0092864` | `f65be96227ac51637de8606185ba59f0ad2139c44f0186eba321174fdcf2cfa7` |

完整提示词摘要、任务映射、100 张运行时图像的尺寸和哈希记录在 `assets/generated/approved/remaster/provenance.json`。

## 运行时证据

- 截图：`assets/generated/approved/review/directional_combat_runtime.png`
- 截图 SHA-256：`cb3e7cbe41783633c8fe2f6c436b2e096f48939d54c18d14026ff58c97b20f1a`
- 截图为实际废料场场景实例，玩家和五类敌人同时使用不同方向的正式立绘。
- `tools/testing/verify_click_combat.gd` 使用实际相机、输入动作、物理射线、武器弹药与权威伤害链，验证玩家和敌人反向移动/面向会切换素材；随后点击原胶囊外的上半身轮廓，确认弹药减少且目标生命值下降。

## 验证命令

```sh
godot --headless --editor --quit --path .
godot --headless --path . --script res://tests/run_all.gd
python3 tests/tools/test_remaster_quality.py -v
godot --headless --path . --script res://tools/testing/verify_click_combat.gd
godot --path . --script res://tools/testing/capture_directional_combat_review.gd
```
