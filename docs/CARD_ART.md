# 用户手绘卡面接入

2026-11-07 接收 32 张画稿及 `GAME卡牌.docx`。只更新表现层，不改变费用、效果、花色、点数、随机数或回放。借鉴《Slay the Spire》的信息层次：费用与花色点数位于上方，标题、主插画、效果和范围依次排列；不使用该游戏的原始美术或卡框。

## 对应关系

画稿顺序遵循附件顺序；卡牌顺序来自 Word。文档中有 4 个没有配图的条目，不能用数组下标直接配对。以下根据图案语义和文档顺序建立稳定 ID 映射，原图名、原图 SHA-256、处理后 SHA-256 和 Word 条目序号保存在 `assets/card_art/manifest.json`。

| 画稿 | 名称 | 稳定 ID |
|---|---|---|
| 1 | 斩击 | slash_new |
| 2 | 交锋 | crossfire_new |
| 3 | TUSK | tusk_new |
| 4 | 天人感应 | heavenly_sense_new |
| 5 | 钢筋铁骨 | iron_body_new |
| 6 | 耸肩无视 | shrug_off_new |
| 7 | 净化 | purify_new |
| 8 | 快速愈合 | rapid_healing_new |
| 9 | 强力解毒 | antidote_new |
| 10 | 强身健体 | hearty_meal_new |
| 11 | 平心定气 | calm_mind_new |
| 12 | 灵魂抽取 | soul_drain_new |
| 13 | 壁垒拆除 | barrier_break_new |
| 14 | 破甲 | armor_break_new |
| 15 | 撬棍 | crowbar_new |
| 16 | 一把菜刀 | cleaver_new |
| 17 | 刺剑 | rapier_new |
| 18 | 阔斧 | broad_axe_new |
| 19 | 贯穿长枪 | piercing_lance_new |
| 20 | 荆棘铠甲 | thorn_armor_new |
| 21 | 律动盔甲 | rhythm_armor_new |
| 22 | 恐盾 | fear_shield_new |
| 23 | 强力壳 | strong_shell_new |
| 24 | 不屈之心 | unyielding_heart_new |
| 25 | 赫尔墨斯之翼 | hermes_wings_new |
| 26 | 仪式匕首 | ritual_dagger_new |
| 27 | 零日炸弹 | zero_day_bomb_new |
| 28 | A+ | a_plus_new |
| 29 | 硫磺火 | sulfur_fire_new |
| 30 | 谷底石 | rock_bottom_new |
| 31 | 活木甲 | living_wood_new |
| 32 | 迷途 | lost_path_new |

“重振旗鼓、终局、运筹、花绒戒”在这批中未见对应画稿，暂沿用类别图标，不挪用其他牌的图。后续如确认不同对应，修改导入脚本的 `DRAWINGS` 再重建即可。

## 处理与使用

- 原始 JPG 与 Word 存在本机 `docs/source/card_art/2026-11-07/`，该目录不提交、不导出。
- 去除白底，保留线条、完整构图及颜色家族；黑色线条转为暖白、彩色线条调整为适合深背景的亮度。
- 运行时 PNG 为 640×480 透明图，按内容等比缩放，不裁掉长武器、符号尖端或外围线条。32 张 PNG 约 2 MB。
- 每个同名花色/点数副本通过稳定逻辑 ID 共用插画。没有图的卡仍显示原类别图标。
- 手牌、抽牌/打牌动画、悬停大卡、商店和装备详情共用资源。大卡保留完整效果；紧凑手牌显示摘要。
- 实时出牌展示监听公开的 `card_played` 与 `response_played` 事件。完整卡面在棋盘右侧展示约 0.85 秒，同时显示出牌者和目标。连续出牌按顺序展示，AI 继续提交命令。最近出牌可在右侧入口查看，减少动态效果时使用静态卡面。
- 插画为用户提供的项目内容，不将其自动声明为 CC0 或 MIT；作者署名与独立再分发授权由权利人确定。代码仍采用项目 MIT 授权。

## 重建与检查

```bash
python3 scripts/tools/import_card_art.py --source-dir /path/to/images --docx /path/to/GAME卡牌.docx
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/run_card_art_smoke.gd
```

视觉画廊（实际 Godot HandCard 组件）：

```bash
BENGZHUI_ART_CAPTURE_DIR=/absolute/output/path godot --path . --script res://tests/run_card_art_smoke.gd
```

验证 32 个映射均存在、同名副本共用插画、缺图不会使映射错位，以及中英文 1.35 倍文字下完整效果与范围均可见。完整 UI 检查继续覆盖 1280×720、1920×1080、2560×1440。
