# 拉链灯开关批报告（fix/pullchain-light-switch）

- 日期：2026-11-29
- 分支：`fix/pullchain-light-switch`（base `main` @ `a5705cd`）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\pullchain-switch`
- 任务：拆除打字页左上角返回拨杆视觉件与 onBack 接线，原位置改做拉链灯开关（黄铜链座＋珠链＋圆球拉头），灯光开关控制顶部暖光氛围并落盘。
- 参考图：`C:\Users\13359\pullchain-ref-brass-asset.webp`／`pullchain-ref-mockup-light-on.webp`／`pullchain-ref-storyboard.webp`。

## 1. 结论

1. 左上返回拨杆视觉件与 `TopZone26.onBack` 接线已删除；页面返回只走系统返回（`Index.onBackPress` → 弹栈），未新增任何手动返回按钮。
2. 原位置（设计位 x=30vp）改为 `PullChain26`：黄铜链座＋32 节珠链＋黄铜圆球拉头，球热区双机均 ≥44×44vp；可拖、可点按；松手回弹＋2–3 次递减摆动；静止时 ±0.6° 微摆。
3. 灯光开关已落盘（`typing.lamp.on`，缺省开），双机冷启动后恢复关闭态已实测；暖／冷两态 300ms 交叉淡变；触发时复用现有 AudioService 的最短按键短音作轻咔哒。
4. 右上出纸槽原样保留，双机点按均 `direct export ok`；系统返回双机均从打字页回到主页；键盘输入双机 `committed ch=[q]/[w]`。
5. 构建通过；单测 179 项 / 170 pass / 9 fail，失败集合与 `a5705cd` 基线完全相同（无新增红）。
6. **过程中发现并修复了一个自己引入的触摸回归**（详见 §8）：第一版把光晕做成全屏覆盖层，`HitTestMode.None` 版本堵住键盘 `onTouch`（Q／RETURN 无响应），`Transparent` 版本堵住纸面拖动 `PanGesture`。最终把光池拆到 `Lid26`（机身侧）与 `PaperPanel26`（纸面侧）内部，键盘与纸面拖动恢复。

## 2. 改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/type26/Parts26.ets` | `TopZone26` 删除返回拨杆视觉件／`onBack`；`Lid26` 增加机身侧光池（暖／冷两张预渲染 PNG）；`PaperPanel26` 增加纸面侧光池（裁到纸幅、文字之下） |
| `entry/src/main/ets/components/type26/PullChain26.ets` | **新增**：`PullChain26`（链座／珠链／球／拖拽与点按／回弹摆动／静止微摆） |
| `entry/src/main/ets/components/type26/Carriage26.ets` | 接收灯光参数，换算成纸局部坐标传给 `PaperPanel26` |
| `entry/src/main/ets/components/type26/Stage26.ets` | 新增 `chainZone` 覆盖层（55%×55% 左上区域，zIndex 20）；顶栏仍 zIndex 10 |
| `entry/src/main/ets/pages/Index.ets` | `@State lampOn`＋冷启动读取；`toggleLamp()`；拉链/光池几何；`stageChain` 槽位；注入 Lid/Carriage 灯光参数；引导锚点与文案调整 |
| `entry/src/main/ets/services/AppPreferences.ets` | 新键 `typing.lamp.on`（boolean，默认 true）并登记 |
| `entry/src/main/ets/services/AudioService.ets` | `playChainClick()`：复用 `SoundRole.BACKSPACE`（key-alt-01.ogg，0.090s） |
| `entry/src/main/resources/base/element/string.json` | 打字页引导第 1 条改为「点按或拉一下左上链子开关灯」；删除「左上拨杆＝返回」；启动引导第 1 页「拉拨杆换行」改为「按回车换行」 |
| `entry/src/main/ets/model/GuideAnchorMap.ets` | 打字机锚点 `typewriter__lever` → `typewriter__pullchain` |
| `tools/tests/guide-keys.test.mjs` | 锚点断言同步改名（该用例仍属基线既有红，见 §5） |
| `entry/src/main/resources/rawfile/ui-parts/lamp-glow-warm.png`／`lamp-glow-cool.png` | **新增**：1024×1024 预渲染软径向光晕 |
| `tools/make-lamp-glow.py` | **新增**：两张光晕的生成器（可复现） |
| `entry/src/main/resources/rawfile/ASSET-MANIFEST.md` | 新增 §9 记录两张贴图与 HAP 体积 |

## 3. 交互与动画参数

| 项 | 值 | 说明 |
|---|---|---|
| 挂点 | x=30·xk，y=46·yk | 沿用原返回拨杆的 30vp 设计位 |
| 基准链长 | 170·sy | 32 节珠链（珠距 5.2·sy，珠径 4.6·sx） |
| 黄铜球 | 直径 24·sx | 做旧黄铜渐变＋球面高光＋吊环 |
| 球热区 | `max(44, 24·sx)` 见方 | 实测平板 106×106px＝44.6×44.6vp；手机 149×149px＝44.1×44.1vp |
| 触发阈值 | 18·sy | 下拉过程中越过阈值即触发一次（锁存，松手不重复） |
| 最大下拉 | 64·sy | 链长跟手增长，角度跟手横移（±26°） |
| 回弹 | 链长 170ms EaseOut 回 0 | 摆动 6 段：100/95/85/80/70/65ms ≈ 495ms，幅度首摆 6° 递减到 0 |
| 点按 | 轻拽 12·sy（90ms）后回弹 | 与拖动共用回弹链；拖动结束 400ms 内的合成 click 忽略 |
| 静止微摆 | ±0.6°，单程 3600ms（一个来回 7.2s） | 实测 1.5s 间隔球心横移 3.6px（≈1.5vp） |
| 灯光 | 暖 ↔ 冷 300ms EaseInOut | 两张 PNG 透明度交叉淡变；灯态落盘 |

## 4. 灯光落点（先确认再新增）

现行代码里**没有**可接管的顶部光晕层（全仓 `radialGradient`／`.blur()` 光影在批 40 已被移除，批 40 实证真机渲染成亮黄色块）。因此本批新增预渲染 PNG 光池，并刻意拆成两处承载：

- **机身侧**：`Lid26` 内，柔光贴图之上、倒角线／螺丝之下 → 只染机身，所有纸面与 UI 铬件都在它上面。
- **纸面侧**：`PaperPanel26` 内，纸纹之上、横线／文字之下，裁到纸幅。

两层同一张图、同一屏幕中心（`machineW*0.38`, 链球 y+10），在纸边处 alpha 连续，只是底层材质不同。这样满足「纸面与机身上方、UI 铬件下方」，且不会产生任何全屏命中层（见 §8）。

## 5. 构建与单测

- 依赖：`ohpm install --all` 完成（本树初始无 `oh_modules`）。
- 构建：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  - 结果：**BUILD SUCCESSFUL**，43 tasks，0 ERROR；WARN 均为既有（AudioService 能力、2in1、`document_view__body` 重复 id）。
  - debug signed HAP：**137,506,190 B**（`a5705cd` 基线 137,254,173 B，+252,017 B；新增两张 PNG 共 162,779 B）。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs`
  - **179 tests / 170 pass / 9 fail**。
  - 9 项失败与 `a5705cd` 基线相同：`arch-single-drive-p20`、`frame-clock-p17`、`gpu-crash-fix`、`knob-static` 整文件，`customize` 2 项、`stats-static` 1 项、`guide-keys` anchorId 1 项（该用例同时断言已废弃的 `typewriter__function_row`，非本批引入）。**新增红 0**。

## 6. 双机验真

设备：

| 设备 | 连接 | 系统 |
|---|---|---|
| 平板 MLR-AL10 | `192.168.5.133:42355` | HarmonyOS（1600×2560） |
| 手机 Nova ADA-AL00U | USB `2UCUT24724009680` | HarmonyOS（1224×2776） |

每轮开始前均已执行 `power-shell timeout -o 2147483647`＋`power-shell wakeup`＋`power-shell setmode 602`，snapshot 平均亮度平板 58.33／手机 73.15（>20，亮屏）。

截图（`docs/shots/`，均为真实 PNG）：

| 号 | 文件 | 内容 |
|---|---|---|
| 4057 | `4057_pullchain_tablet_rest_on.png` | 平板：链子静止＋开灯 |
| 4058 | `4058_pullchain_tablet_midpull.png` | 平板：拉链中途（链子拉长、球过横尺，开灯） |
| 4059 | `4059_pullchain_tablet_light_off.png` | 平板：关灯（冷暗） |
| 4060 | `4060_pullchain_tablet_light_on.png` | 平板：开灯（回弹静止后） |
| 4061 | `4061_pullchain_phone_rest_on.png` | 手机：链子静止＋开灯 |
| 4062 | `4062_pullchain_phone_midpull.png` | 手机：拉链中途 |
| 4063 | `4063_pullchain_phone_light_off.png` | 手机：关灯 |
| 4064 | `4064_pullchain_phone_light_on.png` | 手机：开灯 |
| 4065 | `4065_pullchain_tablet_persist_off.png` | 平板：关灯后冷启动，灯态仍关 |
| 4066 | `4066_pullchain_phone_persist_off.png` | 手机：关灯后冷启动，灯态仍关 |
| 4067 | `4067_pullchain_tablet_typing_smoke.png` | 平板：键盘输入 q／w 正常（触摸回归修复证据） |
| 4068 | `4068_pullchain_phone_typing_smoke.png` | 手机：键盘输入 q／w 正常 |

逐项：

| 项 | 结果 | 证据 |
|---|---|---|
| 返回拨杆消失 | **通过** | 双机 `dumpLayout` 均无 `typewriter__lever`；`typewriter__pullchain` 存在，bounds 平板 `[79,744][185,850]`、手机 `[27,773][176,922]` |
| 拉链灯可点按 | **通过** | 双机 hilog `pullchain lamp on=1/0` 多次；4059/4060、4063/4064 |
| 拉链可拖动且中途可见 | **通过** | uinput 触摸按下＋8s 平滑移动，移动中 screenCap 抓到链子拉长（4058/4062）；松手后回弹（4060/4064） |
| 开灯暖黄／关灯冷暗 | **通过** | 上部取样区均值：平板开 (94.2,84.9,73.4) vs 关 (66.1,63.3,62.2)；手机开 (93.2,85.8,74.8) vs 关 (66.4,65.1,63.8) |
| 灯态落盘 | **通过** | 关灯 → `aa force-stop` → 冷启动 → 进打字页，区域均值仍为冷态（平板 67.6,64.7,63.5／手机 68.9,67.5,66.0）；4065/4066 |
| 出纸槽仍可导出 | **通过** | 最终构建双机点按：`export slot tap -> direct export`；`direct export ok format=text path=.../exports/carriage-1795886907263.txt`（平板）／`...907727.txt`（手机）。沙箱目录 `ls` 被系统 Permission denied，故以 App 自身成功日志为证 |
| 系统返回仍可用 | **通过** | 双机 `uitest uiInput keyEvent Back`：平板 `onBackPress depth=2`，随后 dump 双机均为 `home__hero=True`、`p26_stage=False` |
| 键盘输入未回归 | **通过** | 双机 `committed ch=[q]`、`committed ch=[w]`；4067/4068 |
| 纸面拖动未回归 | **通过** | 平板 23 行纸，uinput 触摸拖纸：`paperPan dy=83.3 off=83.3 max=89.0`；A/B 证明第一版全屏光层会令 `paperPan` 完全不触发（§8） |
| 静止微摆 | **通过（量测）** | 静止 1.5s 两帧：球心横移 3.6px（≈1.5vp），链区 2.66% 像素 >30，属极轻微摆动 |

## 7. 量测补充

- 拉链中途球心位移：平板 +114.8px（≈48vp，最大 83.8vp）、手机 +133.7px（≈40vp，最大 64vp）；两张 mid 图均为移动中截帧，非松手后。
- 光池中心/尺寸：`centerX=0.38·machineW`、`centerY=球心+10·yk`、`size=1.05·machineW`。
- 无 `radialGradient`／`.blur()` 新增；真机无黄块（4057–4068 目视）。

## 8. 过程中发现并修复的触摸回归（如实记录）

第一版把光池做成 Stage26 的全屏覆盖层：

1. `HitTestMode.None`：全屏节点位于键盘之上，Q／RETURN 点击无响应（`onCapDown` 不触发，无 `committed`）；出纸槽 onClick 和球体 onClick 仍正常。根因是全屏 None 节点参与命中链。
2. 改 `HitTestMode.Transparent` 后：键盘恢复，但纸面拖动 `PanGesture` 完全不触发（23 行纸、`max=89vp` 时仍无 `paperPan` 日志）。A/B：移除该层后 `paperPan` 立即出现。
3. 最终方案：**取消全屏光层**，光池拆进 `Lid26` 与 `PaperPanel26` 内部（§4）。最终构建键盘与纸面拖动均恢复正常（§6 两行证据）。

同时把拉链覆盖层从「全屏 Transparent」收窄为左上 55%×55%（`p26_chain_layer`，实测平板 880×1408px），避免全屏命中层再次影响键盘。

## 9. 缺口与限制（如实报缺）

1. **300ms 渐变的中间帧未抓到**：`uitest screenCap` 单帧 400–500ms（本批实测 517–549ms），大于 300ms 窗口；只验证了两端状态与代码常量，不给中间帧截图。
2. **音效未耳听**：`playChainClick()` 复用现有 key-alt-01 短音（0.090s），hlog 无独立音效日志；是否「轻咔哒」合适需用户耳听确认（AGENTS 列为需用户实际参与项）。
3. **摆动次数未逐帧验证**：代码为 6 段递减目标（约 495ms，首摆 6°），仅能证明松手后链子回到静止；逐帧观感需用户录屏。
4. **纸面拖动只在平板 23 行纸上验证**（手机纸在默认行数下 `max=0`，设计上不可拖）；未做手机可拖状态的单独取证。
5. **门图基线未跑**：本批改变 1920s 静止像素（左上链子、上部光池），`docs/shots/3578/3579` 等既有 30 阈值门图会 FAIL，需按 AGENTS §5 仪式由批准人确认后重拍；本分支不合并 main，故未动基线。
6. **灯态缺省为「开」**：首次安装／清数据后的打字页会比旧版更暖。若产品希望缺省冷态，只需把 `PrefRegistry` 的 `typing.lamp.on` 默认值改为 `false`，其余不动。
7. **沙箱导出文件无法用 hdc `ls`/`run-as` 复核**（系统 Permission denied、无 `run-as`），以 App 自身 `direct export ok` 日志与路径为证。

## 10. 复现与回滚

- 生成光晕：`python tools/make-lamp-glow.py`
- 构建：见 §5。
- 回滚灯效：删/改 `PrefRegistry` 的 `typing.lamp.on` 缺省值即可控制首次状态；回滚整套改动按本分支 revert。
- 关键 id：`typewriter__pullchain`（球热区，兼引导锚点）、`p26_pullchain`（组件根）、`p26_chain_layer`（左上覆盖层）。
