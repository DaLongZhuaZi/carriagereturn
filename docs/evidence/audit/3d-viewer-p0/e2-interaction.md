# E2 · 自定义场景与交互实测（双机）

日期：2026-12-03
构建：`3d-viewer-p0`，signed HAP，平板 MLR-AL10 + 手机 ADA-AL00U 均安装运行。

## 场景与相机参数（P0 临时值，P1 需按台调）

- `Scene.load($rawfile('3d/1920s-upright-p0.glb'))`，超时 8 s。
- 相机：FOV 34°、near 0.02、far 20、`clearColor = #241c16`；默认 yaw 0、elev 12°、dist 0.82，
  目标 `(0, 0.146, 0.010)`（preview.html 反算）。
- 灯光：3 盏 Directional（key `(0.45,2.15,1.25)` 强度 3.0；fill `(-1.15,1.05,0.85)` 1.2；
  rim `(0.15,1.35,-1.5)` 2.0），环境间接光 0.42/0.40/0.37。
- 预设 6 个：正面／右前／左侧／背面／俯视／键盘，参数由 preview.html 的 `VIEW_PRESETS` 反算。
- 爆炸向量直接移植 preview.html `PART_DEFINITIONS.explodeDir`（模型本地坐标）。

## 手势方向分流（D4）

实现：`Component3D` 设 `hitTestBehavior(HitTestMode.None)`，触摸交给外层容器；
外层 `GestureGroup(Parallel)`：
- 单指 `PanGesture(direction: Horizontal)` → 转台 yaw；
- 单指纵向不被 viewer 识别，交给页面 `Scroll`；
- 双指 `PinchGesture` → 相机距离；
- 双指 `PanGesture(fingers: 2, direction: Vertical)` → 俯仰，clamp ±35°；
- `TapGesture` → 归一化坐标 → `Camera.raycast`。

### 实测矩阵

| 项 | 平板 | 手机 | 证据 |
|---|---|---|---|
| 模型渲染／颜色 | 通过 | 通过 | 5072/5073（平板）、5087（手机） |
| 横向拖动转台 | 通过（hilog `orbit dx=… yaw=…`） | 通过 | 5076、5088 |
| 纵向拖动归页面 Scroll | 通过（Component3D bounds 237–997 → 237–666） | 通过（337–1215 → 337–488） | 5078、5089 |
| 双指捏合缩放 | 通过（dist 0.82 → 0.328） | 通过（dist 0.82 → 0.411） | 5079、5090 |
| 双指上下俯仰 | 通过（elev 12° → 35°，clamp） | 通过（elev 12° → 32°） | 5080、5091 |
| 点选 raycast | 通过（命中 body_side_wall_right → 机身） | 通过（命中 keyboard_ivory_keycaps_44_i30 → 键盘） | 5081、5092 |
| 列表行定位高亮 | 通过（字臂组） | 通过（键盘） | 5083、5092 |
| 节点显隐 Toggle | 通过（keyboard off） | 通过（keyboard off） | 5082、5093 |
| 预设 chip | 通过（俯视） | 未逐一点，机制同平板 | 5084 |
| 爆炸 Slider | 通过（50%） | 未测（P0 非必需） | 5085 |
| 复位按钮 | 通过（爆炸 0、显隐全开、自动旋转恢复） | 通过 | 5086 |

hilog 标签 `ViewerP0`；关键行示例：

```
orbit dx=1.9 yaw=6.924
pitch dy=-0.5 elev=0.611
zoom ratio=1.005 dist=0.328
raycast hit node=keyboard_ivory_keycaps_44_i30 path=.../keyboard/ count=4
highlight part=typebar_basket dist=0.320
visible part=keyboard on=false
```

## 高亮（D7 三件套，材质不动）

- 节点级缩放脉冲：1.0 → 1.03 → 1.0，480 ms 两轮（`node.scale`，不改材质）；
- 相机框住：target 移到部件包围盒中心，dist = 半径 × 3.2；
- 底部信息条：显示中文名 + 命中节点路径。
- 未使用 emissive；符合「材质跨部件共享，emissive 方案作废」的实测结论。

## 本阶段发现并修掉的两个交互缺陷

1. **拖动结束误触发点选**：Pan 与 Tap 同处 Parallel 组，拖动后 Tap 仍触发 raycast，
   出现「拖完自动选中机身」。修法：`gestureMoved` 标志，Pan/Pinch 的 update 置真，
   Tap 命中时若为真则抑制（hilog `tap suppressed after drag`）。
2. **纵向拖动被 Component3D 吞掉**：未设 `hitTestBehavior` 时页面 Scroll 收不到纵向手势。
   修法：`Component3D.hitTestBehavior(HitTestMode.None)`，自定义场景本就没有内置手势，
   触摸交给外层容器与 Scroll 仲裁。修后双机纵向滚动均通过。

## 已知待调（不阻塞 P0）

- `MIN_DIST = 0.32` 对「高亮框住小部件」过近：字臂组/键盘框住时相机几乎贴到模型内部。
  P1 应按部件半径与包围盒给最小距离，或按部件单独取景。
- 捏合灵敏度偏高：一次 2.5× 手势把 dist 从 0.82 拉到 0.328（clamp 下限），P1 需按屏幕尺寸归一。
- 预设 chip 行在手机右端被裁（可横向滚动），P1 需确认最后一个 chip 的可达性。
