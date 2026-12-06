# 棋盘美术样板

桌框、黄铜护角、青灰地砖和两种特殊格轮廓在 Blender 5.3.0 中制作。Godot 使用斜俯视透视镜头。桌面用 Poly Haven 的绒布与烟熏胡桃木贴图，金币沿用 KayKit 模型。

| 模型 | 三角形 | 标记 |
| --- | ---: | --- |
| `table_rail.glb` | 56 | 单边木框，四边复用，带内嵌细线 |
| `table_corner.glb` | 72 | 四角复用的带铆钉护角 |
| `tile_normal.glb` | 44 | 平面与低对比倒角 |
| `tile_trap.glb` | 108 | 暖色凹槽与四个外角三角标 |
| `tile_event.glb` | 92 | 青色八角嵌边 |

生成可编辑源文件和运行时模型：

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python scripts/tools/build_board_art.py -- \
  --output assets/board_art --blend experiments/board-art/board_kit.blend
```

固定种子对照使用实战镜头和 HUD。在 Godot 中运行 `tests/run_board_art_smoke.gd`，通过环境变量 `BENGZHUI_BOARD_CAPTURE_DIR` 设定截图目录。追加参数 `-- --legacy-board-art` 切换旧棋盘。

## 参考来源

- 桌面配色、透视桌框与窄金属镶边参考无行地 STUDIO 的《交互展示 03》。[视频](https://www.douyin.com/video/7714670718042115368)
- 绒布和木纹漫反射贴图来自 Poly Haven，日期、许可和哈希见第三方资源清单。[Velour Velvet](https://polyhaven.com/a/velour_velvet) · [Smoked Walnut Veneer](https://polyhaven.com/a/smoked_walnut_veneer)
- Godot 材质与 UV 用法参考官方开放示例和社区的材质测试项目。[GitHub 示例](https://github.com/godotengine/godot-demo-projects/tree/master/3d/material_testers) · [Godot 社区资产库](https://store.godotengine.org/asset/godot-foundation/material-testers-demo/)
- Blender 中绒布随视角变化的表现参考 Principled BSDF 的 Sheen 说明和 Blender Artists 的材质讨论。[Blender 文档](https://docs.blender.org/manual/en/latest/render/shader_nodes/shader/principled.html) · [Blender Artists](https://blenderartists.org/t/velvet-shader-using-new-principled-bsdf-branch/1414294)
