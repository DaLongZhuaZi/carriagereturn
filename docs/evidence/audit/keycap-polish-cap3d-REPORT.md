# 键帽打磨批（keycap/polish-cap3d）交付报告

- 日期：2026-12-02
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\keycap-polish`
- 分支：`keycap/polish-cap3d`（基底 `origin/main` 8fe1063）
- 范围：只改十张 cap3d 图（五机 matte 与 space 各一）；键位几何、字母绘制、零件登记、主题页缩略图、收藏图均不动。
- 结论：十张终版已落盘，双机实拍完成，门图 A/B 通过（frame 三区 0.00%，keyboard 区变化为预期），单测与基线失败数一致（179/171/8，零新增）。

## 0. 一句话摘要

五机键帽从“1920s 亮面象牙圆柱 / 1930s 与 1950s 几乎一样的暖色平顶圆柱 / 1960s 现代方键 / 2020s 偏淡方键”改为同一渲染管线下的五个可辨年代形：1920s 亮面象牙圆柱碟面高光（不变）、1930s 哑面骨白深碟、1950s 暖奶油碟面＋双色边、1960s Selectric 圆角方碟浅灰、2020s 方形冷灰深碟＋亮边线；空格条与同机键帽同材质同形，十张均为程序化 numpy/PIL 确定性重生（固定种子，无 AI 生图）。

## 1. 五机 cap3d 审计（改动前 → 改动后）

| 机型 | 改动前（8fe1063 实图） | 改动前问题 | 改动后 |
|---|---|---|---|
| 1920s 直立式 | 亮面象牙圆柱，碟面与高光（AI 生图质感） | 方向本身正确，保留 | 程序化重现亮面象牙圆柱：椭圆碟面、左上大高光斑、右侧竖向光泽；尺寸/文件不变 |
| 1930s 便携式 | 暖色圆柱平顶、无碟面、无高光 | 键盘尺度下与 1950s 几无区别 | 哑面骨白（顶面 `#E8E2D4`），碟深 0.155，顶面竖向渐变＋窄边柔光，哑光微颗粒 |
| 1950s 流线型 | 暖色圆柱平顶、无碟面、无高光 | 与 1930s 几乎同图 | 暖奶油（`#EEE0C1`）低圆盘，碟深 0.135，顶面外缘一圈哑光深奶油双色边 `#AC9470` |
| 1960s 电动式 | 方形深灰平顶，像现代键盘 | 与真机 Selectric 雕塑键不符 | Selectric 式圆角方碟面浅灰（`#D2D1CC`），碟深 0.200，底裙圆角过渡＋碟内阴影，无高光 |
| 2020s 现代机 | 方形冷灰平顶、偏淡易糊 | 平、淡、与 1960s 分不开 | 方形冷灰（`#B2BEC7`），碟面加深 0.160，外缘细亮线，侧壁深一档增强轮廓 |

共同变化：五机空格条与同机按键帽同材质同形；键帽图仍 503×512 RGBA、空格条仍 1024×270 RGBA；文件名全部不变；图内无字母（字母继续由 `KeyGrid.ets` 的 ArkUI Text 叠加）。

## 2. 样品与经监看确认的方法

- 样品目录：`docs/evidence/audit/keycap-polish-sample/`（1930s/1950s 的 before/after、comparison、`METHOD.md`）。
- 方法：`tools/make-keycap-assets.py`，仿 `tools/make-topcover-assets.py`：几何＋解析高度场碟面＋Lambert/Blinn 着色＋固定种子微颗粒；内部 3× 超采样，预乘 alpha + Lanczos 下采样；固定 `SEED = 20261202`；两次独立渲染 SHA-256 逐字节一致（10/10 文件相同）。
- 监看第 3 轮纠正（空格条）：首版空格条亮面顶面只占条高约 54%，上下深色包边各约 22%，读成“深色框里的亮色嵌条”。修正为顶面 ≈90% 条高（方角条 0.88），侧壁 AO/加深大幅减弱；修正后 x=512 处 lum>200：1930s 121/133≈91.0%、1950s 106/133≈79.7%，监看第 4 轮复测为 109/121≈90%、105/121≈87%，通过。键帽参数未动。
- 样品提交：`3a3b24a`（初版）、`1ad849b`（空格条修正）；监看第 4 轮通过后进入阶段 2。

## 3. 十张前后对比

总览图：`docs/evidence/audit/keycap-polish-cap3d-before-after.png`（上五张按键帽、下五张空格条，均 before/after）。

| 文件 | 尺寸 | 终版 SHA-256（前 16 位） |
|---|---|---|
| `cap3d-1920s-matte.png` | 503×512 RGBA | `17a49fe8e467226e` |
| `cap3d-1930s-matte.png` | 503×512 RGBA | `e0a39382a549779a` |
| `cap3d-1950s-matte.png` | 503×512 RGBA | `8fa4df56ec354b05` |
| `cap3d-1960s-matte.png` | 503×512 RGBA | `553f268fa7282f06` |
| `cap3d-2020s-matte.png` | 503×512 RGBA | `45b836017180485f` |
| `cap3d-space-1920s.png` | 1024×270 RGBA | `c520da6905caa95f` |
| `cap3d-space-1930s.png` | 1024×270 RGBA | `10f98c36b72ab05d` |
| `cap3d-space-1950s.png` | 1024×270 RGBA | `6a8edfd1bc2584d8` |
| `cap3d-space-1960s.png` | 1024×270 RGBA | `cf091d1fc2d6747e` |
| `cap3d-space-2020s.png` | 1024×270 RGBA | `d1f1b63144560292` |

完整 SHA-256 清单：`docs/evidence/audit/keycap-polish-assets.txt`。旧图在覆盖前已备份到 `docs/evidence/audit/keycap-polish-backup/`（10 张，基底原文件）。

## 4. 双机实拍与逐项验证

设备：平板 MLR-AL10（1600×2560）`192.168.5.133:42355`；手机 Nokia ADA-AL00U（1224×2776）`2UCUT24724009680`。截图 4645–4666，均已存 `docs/shots/`。

| 项 | 平板 | 手机 | 结果 |
|---|---|---|---|
| 门图 A1／A2（改动前构建，同一会话） | 4645／4646 | 4656／4657 | 四区全部 0.00%（静止） |
| 门图 B1／B2（本批构建） | 4647／4648 | 4658／4659 | 四区全部 0.00%（静止） |
| 打字页 1920s | 4649 | 4660 | 亮面象牙圆柱，高光/碟面可见 |
| 打字页 1930s | 4650 | 4661 | 哑面骨白，碟面明显，与 1950s 可辨 |
| 打字页 1950s | 4651 | 4662 | 暖奶油低盘，双色边可见 |
| 打字页 1960s | 4652 | 4663 | 圆角方碟浅灰，Selectric 读感 |
| 打字页 2020s | 4653 | 4664 | 冷灰方键，深碟＋细亮边 |
| 主题页「键盘帽形」行 | 4654 | 4665 | 行内圆形/圆角方形两项正常，无新残留（缩略图按范围不动） |
| 收藏页 | 4655 | 4666 | 五机卡片完整，照片未动 |

辅助总览：`docs/evidence/audit/keycap-polish-five-machines-crops.png`（平板/手机五机键盘区裁切对照）。五机键盘区平均色（平板键盘区）分别为 1920s (85.6,75.8,68.2)、1930s (84.1,81.8,75.1)、1950s (190.2,174.8,151.1)、1960s (142.7,137.3,131.5)、2020s (84.7,88.6,88.0)，肉眼与数值均可辨。

实拍前置：两台均先 `bm clean` 装改动前构建、冷启、跳过引导、空纸、灯默认开；`MainScreen: parts` 平板 `paperTop=295.6 paperBox=109.6`、手机 `paperTop=124.9 paperBox=87.0`，符合空纸口径。后续 B 构建 `install -r` 保留数据复测。状态 JSON：`keycap-polish-state-tablet.json`／`-phone.json`。

## 5. 门图 A/B 变化量（基线不替换）

同会话增量：A＝基底 `8fe1063` 构建（MD5 `6c1613f639d75a0ce273ae5b01f2f740`，136,132,114 B）；B＝本批构建（MD5 `33e487ae7fe92631f3b21ca8d4993703`，135,898,645 B）。

| 设备 | 对比 | keyboard | frame_left | frame_mid | frame_right | 判定 |
|---|---|---|---|---|---|---|
| 平板 | A1 vs A2 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 平板 | A1 vs B1 | **10.80% / max 251** | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 预期变化 |
| 平板 | B1 vs B2 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 手机 | A1 vs A2 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |
| 手机 | A1 vs B1 | **7.20% / max 253** | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 预期变化 |
| 手机 | B1 vs B2 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | 0.00% / max 0 | PASS（静止） |

- **变化定位**：键盘区差异全部来自十张 cap3d 图（按键帽与空格条换图）；frame 三区（车架左/中/右）逐像素 0.00%、max 0，说明车架、纸面、打字机构等未受影响。keyboard 区占比平板 10.80%、手机 7.20%，原因是键帽材质/明暗整体改变（尤其 1930s/1950s 由暖平顶换成骨白/奶油深碟、1960s/2020s 方键重绘），属任务书允许且预期的键盘区变化。基线文件 `3578`／`3579` 未替换（`git status` 无这些文件）。
- 门图 JSON：`keycap-polish-gate-tablet-AA/AB/BB.json`、`keycap-polish-gate-phone-AA/AB/BB.json`。

## 6. 单元测试

- 命令：`node --experimental-strip-types --test tools/tests/*.mjs`
- 本批（终版）：179 tests / 171 pass / 8 fail（exit 1）
- 改动前基底 `8fe1063` 纯净副本：179 tests / 171 pass / 8 fail（同样的 8 项）
- **失败数与基线一致、零新增**。8 项既有失败：`arch-single-drive-p20.test.mjs`、字号范围、生效字号、`CustomizePage` 入口、`frame-clock-p17.test.mjs`、`gpu-crash-fix.test.mjs`、`anchorId 全仓唯一`、`SettingsPage 每日目标行`。日志：`keycap-polish-tests.txt`／`keycap-polish-tests-pre.txt`。

## 7. 构建

- 环境：DevEco 26 hvigorw，`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`
- 命令：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap --no-daemon`
- 结果：**BUILD SUCCESSFUL**（终版构建 17s 766ms；日志 `keycap-polish-build.txt`）
- 产物：`entry/build/default/outputs/default/entry-default-signed.hap`，135,898,645 B，MD5 `33e487ae7fe92631f3b21ca8d4993703`
- 对照：改动前基底构建 136,132,114 B，MD5 `6c1613f639d75a0ce273ae5b01f2f740`（差 233,469 B，为十张 cap3d 素材体积变化）

## 8. 未动项

- 键位几何：`KeyGrid.ets` 的键宽表、五个行定义、间距、图例上移比例全部未改。
- 字母绘制/字体/颜色：仍为代码 Text 叠加，图内无字母。
- 零件登记（`PartContract.ets` 等）未改；主题页缩略图与收藏图未改。
- `cap3d-return-v2.png`（红 RETURN）未动；`cap3d-2020s.png`（旧亮面静态分支）未动。
- 未改任何基线图；门图基线 `3578`／`3579` 保持原样。

## 9. 已知限制

1. 主题页「键盘帽形」缩略图是既有通用预览件，按任务书“不动主题页缩略图”未同步新图；实拍中该行不随新 cap3d 变化属预期。
2. 1920s 按“亮面象牙圆柱碟面高光不变”重生，但程序化高光形状是解析近似，与旧 AI 生图不是逐像素一致；在应用尺度肉眼风格一致。
3. 哑光微颗粒在键盘显示尺寸（约 40×51vp）下不可见，仅在中大图/实拍近看可见。
4. 门图 keyboard 区变化为键帽换图的必然结果（平板 10.80%／手机 7.20%），已在 §5 写明；frame 三区 0.00%。
5. 实拍时状态栏时钟/通知与 A 图有差异，均在门图区域外（状态栏顶部 5% 排除），不计入结果。

## 10. 交付与推送回执

- 本批提交：`3a3b24a`（样品）、`1ad849b`（空格条修正）、`c15aed0`（阶段 2 十张终版＋旧图备份）、`6acf48c`（阶段 3/4 双机实拍＋门图＋单测＋REPORT）、`d389db2`（双机实拍脚本）。
- 推送：`git push origin keycap/polish-cap3d` 成功（新建远端分支）。
- 推送回执：推送时本地 HEAD `d389db2f5ce3d601a014c35ac12e37c5dc22c6ed`；`gh api repos/DaLongZhuaZi/carriagereturn/git/refs/heads/keycap/polish-cap3d` 返回 `d389db2f5ce3d601a014c35ac12e37c5dc22c6ed`，远端 HEAD 与本地一致。随后仅追加本回执提交（不合 main，等待 Kit 复核）。
