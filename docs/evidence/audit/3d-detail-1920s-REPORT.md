# 回车 1920s 3D 模型细节优化试点 · 完工报告

- 日期：2026-12-03
- 分支：`3d-detail-1920s`（基底 `405344e`，**未合 main**，待 Kit 复核后由 Kit 合并）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\3d-detail-1920s`
- 范围：仅优化 `1920s-upright`（1920 年代立式打字机）单台模型及配套文案，其余四台（`1930s`、`1950s`、`1960s`、`2020s`）未作改动；磨损、包浆与边角掉漆按任务书留待后续批次。
- 设备：平板 MLR-AL10 `192.168.5.133:42355`、手机 ADA-AL00U `2UCUT24724009680`（均已亮屏常亮并连接 HDC）
- 构建环境：DevEco Studio 26（`G:\DevEco Studio 26\DevEco Studio\sdk`），`hvigorw assembleHap` 构建调试签名 HAP（HarmonyOS Ability Package，鸿蒙安装包）

---

## 0. 结论摘要

| 核对项 | 结果 |
|---|---|
| E0 参考与清单 | 已完成：以仓库既有参考图及 1924 年 Underwood No. 5 实物照片建立清单，落盘 `docs/evidence/audit/3d-detail-1920s-list.md`（提交 `d922441`） |
| E1 几何微细节 | 已完成：按 1924 Underwood No. 5 47 键复原四排字面、补齐镀镍键圈、槽头螺丝、前黄铜铭牌与铆钉、色带轴组件、压纸杆组件、滚花手轮、换行拨杆轴座与双面打字样张（提交 `c670356`） |
| E2 材质与质感 | 已完成：512×512 程序化铸铁皱纹漆法线/粗糙度贴图、镀件高金属度低粗糙度、拉丝字臂组与黄铜分区分级、浅色胶木树脂键面微光泽及橡胶滚筒（提交 `ec1b51a`） |
| E3 正式导出修复 | 已发现并修复主仓导出管线 `writeGLB()` 按 JS 字符串长度而非 UTF-8 字节数补齐 JSON 块 4 字节对齐的缺陷，并统一全部内嵌贴图为 2 的幂（POT）尺寸 |
| GLB 静检与结构 | `4,729,016 B`（MD5 `ba22cd159ea79ff7cb380030b9fc741b`）；465 节点 / 441 网格 / 14 材质 / 9 张 POT 贴图 / 54,978 三角面；6 个顶层部件节点名完整，`shared_acc=0`、`shared_bv=0` |
| 双机真机实拍 | 平板与手机均成功加载真实 3D 渲染（零回落侧视图），4 张核心实拍（双机 hero + 点选「字臂组」）视觉验收通过 |
| 性能与包体量测 | 平板：`Scene.load` 70 ms / `load done` 323 ms / 稳态旋转 60.0–60.5 fps；手机：`Scene.load` 100 ms / `load done` 579 ms / 稳态旋转 60.1–61.1 fps；signed HAP：`154,649,192 B` |
| 静态测试与单测 | Node 静态套件 `179 tests / 171 pass / 8 fail`（与基线完全一致，零新增失败）；`UnitTestArkTS` 编译通过（6.47 s），Windows 本地测试 runner（执行器）65 s 超时未写出结果文件 |
| 硬约束核对 | 6 个顶层部件名不变；用户可见中文与 1920s 文案统一使用「字臂组」且 1920s 相关修改零禁用词；未改动另四台；未合并 `main` |

---

## 1. 分阶段提交记录

| 阶段 | 提交号 | 说明 |
|---|---|---|
| E0 | `d922441` | `docs: record 1920s 3D specimen references and scope` — 建立 1920s 细节优化清单与参考依据 |
| E1 | `c670356` | `feat: detail 1920s keyboard, fittings and typed paper` — 落地 47 键 Underwood No. 5 键帽字面、小零件几何微细节及带打字微卷双面纸张 |
| E2 | `ec1b51a` | `feat: restore 1920s wrinkle enamel and resin key inserts` — 落地程序化皱纹漆贴图、镀件金属度与胶木键面质感分层 |
| E3 | 本次提交 | 正式导出并替换 2 的幂贴图与 UTF-8 对齐修复后的 `1920s-upright.glb`，补充 `preview.html` 与 `string.json` 1920s 文案更新、前后对比及双机实拍证据与本报告 |

---

## 2. E0 清单逐项核对结果

对照 [3d-detail-1920s-list.md](./3d-detail-1920s-list.md) 所列清单，逐项落地情况如下：

| 类别 | 清单项目 | 实际落地情况（源码 / 几何 / 贴图依据） | 状态 |
|---|---|---|---|
| 键面印字 | 1924 Underwood No. 5 四排 47 键印字 | 按实物近照第 4 张复原四排 47 键：`BACK SPACE`、`2–0`、`-`、`TABULAR KEY`、`Q–P`、`¼ ½`、`SHIFT LOCK`、`A–L`、`;`、`@`、`SHIFT KEY`、`Z–/`、`SHIFT KEY`，通过 `2048×512` 程序化不透明贴图图集精确 UV 映射 | 已落实 |
| 键帽结构 | 薄镀镍键圈与略低树脂字面层 | 采用 `LatheGeometry` 车削键帽主体配合独立 `InstancedMesh` 镀镍金属键圈，读字方向按打字者正面视角校准 | 已落实 |
| 小零件 | 前黄铜铭牌与铆钉 | `body_brass_nameplate` 外框配 `512×128` 铭牌面贴图（刻字 `UNDERWOOD` / `STANDARD No. 5`）及左右 `body_nameplate_rivet_l/r` 黄铜铆钉 | 已落实 |
| 小零件 | 槽头螺丝与紧固件 | 新增 `addSlottedScrew` 通用构件，部署于前机身、侧围板、顶盖肩部、振色器、字臂夹板、压纸杆铰链、回车拨杆轴座与背面检修盖 | 已落实 |
| 小零件 | 色带轴机械细节 | 在左右色带盖上方新增 `spool_axis_flange_*`、`spool_axis_pin_*`（轴针）及 `spool_balance_rivet_*`（双平衡铆钉）与顶螺母 | 已落实 |
| 小零件 | 压纸杆与压纸轮组件 | `carriage_paper_bail_rod` 配左右橡胶压纸轮 `carriage_bail_roller_l/r`、两侧镀铬套环 `bail_roller_collar_*` 及铰链支架 `carriage_bail_arm_*` | 已落实 |
| 小零件 | 滚花手轮与换行拨杆 | 左右手轮外周部署 54 齿 `CapsuleGeometry` 实心圆角滚花；左侧新增 `return_lever_pivot_boss` 轴座、`return_lever_pivot_screw` 与弯曲拨杆、拨片 | 已落实 |
| 纸张 | 双面打字样张与自然卷曲 | `paper_sheet_typed_front` 使用 `1024×1024` 自写打字样张贴图（`"THE MORNING EDITION..."`），网格顶点沿纵横方向加入绕滚筒弯折及两侧微翘自然弧度；`paper_sheet_blank_back` 为独立反转面片 | 已落实 |
| E2 材质 | 铸铁底座低幅皱纹漆 | `wrinkleEnamelMaps()` 生成 `512×512` 程序化无缝皱纹法线贴图（`normalScale (0.28, -0.28)`）与打包粗糙度贴图，电介质设定（`metalness = 0`） | 已落实 |
| E2 材质 | 顶盖与烤漆高光区分 | 顶盖肩部与亮黑烤漆（`glossBlackMat`）保持平滑电介质低粗糙度高光，与铸铁皱纹漆形成对比 | 已落实 |
| E2 材质 | 镀件、字臂与黄铜金属度 | 亮镀铬/镀镍配件经 `applyObservedFinishes` 调为 `metalness = 0.97`、`roughness = 0.218`；拉丝钢/字臂组 `metalness = 0.87`、`roughness = 0.30`；暖黄铜 `metalness = 0.88`、`roughness = 0.29` | 已落实 |
| E2 材质 | 胶木键面与黑橡胶 | 浅色键面保留电介质柔和光泽；黑橡胶滚筒与压纸轮 `roughness = 0.69` 配微粗糙度贴图 | 已落实 |
| 保留项 | 磨损、包浆与边角掉漆 | 任务书明确本批不做，完整留待后续批次 | 按计划延后 |

---

## 3. 导出管线故障定位与 GLB 静态对照

### 3.1 问题根因与修复

在首次用正式管线导出的 GLB 上机验收时，平板与手机端均出现 ArkGraphics 3D `Scene.load` 报 `Scene creation failed` 并回落至静态侧视照片的问题。排查定位到两处根因并已全部修复：

1. **GLB JSON 块 UTF-8 字节对齐错误（关键阻塞）**：主仓导出器 `D:\HarmonyAPP\carriagereturn\3d-models\export\export.html` 中的 `writeGLB()` 原先按 JavaScript `string.length`（UTF-16 码元长度）补齐 JSON 块 4 字节对齐空格；模型材质名中包含多字节字符（如 `Cast frame • wrinkle lacquer relief` 与 `— upper coat`），导致 JSON 实际 UTF-8 字节长度与码元长度产生 2 字节偏差，使后续 BIN 块偏移未按 4 字节对齐且总长错位，真机解析直接失败。已在 `export.html` 改用 `TextEncoder` 计算 UTF-8 字节长度并严格补 `0x20` 对齐，同时在 `export-glb.mjs` 新增 `--model-root` 参数以支持直接从工作树目录导出。
2. **贴图 2 的幂（POT）尺寸规范化**：工作树模型文件 `3d-models/1920s-upright/createTypewriter1920sModel.js` 中，将前铭牌贴图由非 2 的幂调整为 `512×128`（原 512 宽比例对齐），并将 47 键贴图图集调整为 `2048×512`，确保导出 GLB 内嵌全部 9 张 PNG 贴图宽高均为 2 的幂，兼容移动端 GPU 采样与 mipmap 生成。

> 说明：`3d-models/export/` 目录位于主仓 `D:\HarmonyAPP\carriagereturn\3d-models\export/`（未被 Git 追踪，当前工作树不含该目录），上述修复已同步留在主仓导出管线中，后续五台重导出均可直接复用。

### 3.2 重导出 GLB 静态指标对照

以基底 `405344e` 的 `1920s-upright.glb` 为基准，经正式管线导出并静态验真：

| 指标 | 基底 `405344e` | 本次 `3d-detail-1920s` 正式件 | 变化说明 |
|---|---|---|---|
| 文件大小 | `3,061,496 B` | **`4,729,016 B`** | 增加高清字面图集、512² 皱纹法线/粗糙度、1024² 纸样与滚花几何 |
| MD5 校验 | `68a8e166e7c26c2f6f48605d9fd64e46` | `ba22cd159ea79ff7cb380030b9fc741b` | — |
| 节点数（nodes） | 382 | **465** | 新增铭牌面、槽头螺丝、平衡铆钉、轴针、套环等 |
| 网格数（meshes） | 361 | **441** | 实例烘焙后每实体独立网格（含 54×2 滚花胶囊与 47 键帽/圈） |
| 材质数（materials） | 11 | **14** | 细化铸铁皱纹、顶盖烤漆、铭牌、样张、胶木等 |
| 贴图数（images） | 16 | **9** | 全部为 POT PNG（`512×512` / `512×128` / `256×128` / `2048×512` / `1024×1024`） |
| 三角面数（triangles） | 36,568 | **54,978** | 精细手轮滚花、倒角及微零件增加 |
| 顶层 6 部件节点名 | `body_frame`、`top_cover`、`typebar_basket`、`carriage_platen`、`keyboard`、`paper_sheet` | **完全一致（6 / 6）** | Viewer 射线点选、高亮、拆解逻辑零破坏 |
| 共享 accessor / bufferView | 0 / 0 | **0 / 0** | 严格满足 ArkGraphics 3D 独立节点资源约束 |
| glTF 扩展需求 | `extensionsRequired = None` | **`extensionsRequired = None` / `extensionsUsed = None`** | 无未支持扩展，纯 glTF 2.0 标准资产 |

注：`compare-glb.py` 在对比 `405344e` 与本版时会如预期报告 5 项结构变更提示（节点数、材质集合、图片像素与三角面数变更），原因为 E1/E2 主动新增了几何体、材质区分与字面/纸面贴图。

---

## 4. 对比渲染与双机真机实拍验收

### 4.1 浏览器前后对照（`preview.html` 同机位渲染）

在相同相机与光照设置下分别加载 `405344e` 旧版与本次正式导出的 `1920s-upright.glb`：

- 整机正面前后对比：[5284_detail1920s_preview_compare_front.png](../../shots/5284_detail1920s_preview_compare_front.png)（1928×756）
- 键盘与前端近景前后对比：[5285_detail1920s_preview_compare_keyboard.png](../../shots/5285_detail1920s_preview_compare_keyboard.png)（1928×756）

前后对比肉眼可见：旧版空白键帽已替换为清晰可读的 47 键字母与功能键；铸铁机身呈现出细密皱纹漆质感，顶盖保持深黑镜面对比；前横梁黄铜铭牌呈现框线与 `UNDERWOOD STANDARD No. 5` 字样及两侧铆钉；手轮滚花由细长条改为圆角胶囊滚花，压纸杆与色带轴补全轴针、法兰和紧固螺丝；纸张由素白转为双面微卷打字样张。

### 4.2 鸿蒙双机收藏详情页真机实拍

调试签名 HAP（`entry-default-signed.hap`，`154,649,192 B`，MD5 `076ef08a361fb0450e17ab033ff03da3`）已覆盖安装至双机，进入「收藏」详情页切换至 1920s 机型，实拍与 `hilog` 验证如下：

| 设备 | 实拍截图 | 画面核验 | `hilog` 加载与帧率实测 |
|---|---|---|---|
| 平板 MLR-AL10 (`192.168.5.133:42355`, 1600×2560) | [5286_detail1920s_tablet_hero.png](../../shots/5286_detail1920s_tablet_hero.png)（hero）<br>[5287_detail1920s_tablet_pick.png](../../shots/5287_detail1920s_tablet_pick.png)（点选「字臂组」） | 真实 3D 模型渲染，零回落；整机 6 部件齐全；点选「字臂组」后镜头近景框住扇面与数字行/首字母行，`2–0`、`Q–P` 与镀镍键圈、槽头螺丝、压纸杆清晰可见；底部提示栏与部件开关显示「字臂组」 | `Scene.load ok root=rootNode_ children=1 ms=70`；6 个 `parts:` 全部命中；`load done ms=323`；稳态旋转 **`60.0–60.5 fps`** |
| 手机 ADA-AL00U (`2UCUT24724009680`, 1224×2776) | [5289_detail1920s_phone_hero.png](../../shots/5289_detail1920s_phone_hero.png)（hero）<br>[5290_detail1920s_phone_pick.png](../../shots/5290_detail1920s_phone_pick.png)（点选「字臂组」） | 真实 3D 模型渲染，零回落；整机黑皱纹漆与黄铜铭牌、纸张打字字样清晰；点选「字臂组」后近景同样清晰读出 `BACK SPACE`、`2–0`、`TABULAR KEY`、`Q–P`、`SHIFT LOCK` 及色带/槽头螺丝；文案为「字臂组」 | `Scene.load ok root=rootNode_ children=1 ms=100`；6 个 `parts:` 全部命中；`load done ms=579`；稳态旋转 **`60.1–61.1 fps`** |

---

## 5. 构建与测试检查结果

1. **HAP 构建**：`hvigorw.js assembleHap --mode module -p product=default -p buildMode=debug --no-daemon`（设置 `$env:DEVECO_SDK_HOME`）构建成功（耗时 23.332 s），产物 `entry-default-signed.hap` 大小 `154,649,192 B`（MD5 `076ef08a361fb0450e17ab033ff03da3`）。
2. **Node 静态套件**：执行 `node --experimental-strip-types --test tools/tests/*.mjs`，共 **179 tests / 171 pass / 8 fail**；失败的 8 项与基线报告完全一致，零新增失败：
   - `tools/tests/arch-single-drive-p20.test.mjs`
   - `字号：范围 12–26，坏输入回落 17（不套 17 下限）`
   - `生效字号：userSize<=0／NaN → computed 现算值`
   - `CustomizePage：两个入口行 + 字号滑杆 + 每机字体（不破坏旧回调）`
   - `tools/tests/frame-clock-p17.test.mjs`
   - `tools/tests/gpu-crash-fix.test.mjs`
   - `anchorId 全仓唯一且每页按 §6 配对表挂到目标组件`
   - `SettingsPage / SettingsRow：每日目标行`
3. **DevEco 本地单元测试**：执行 `hvigorw.js --mode module -p module=entry@default -p product=default -p buildMode=debug test --no-daemon` 时，`UnitTestArkTS` 编译阶段在 6.472 s 成功通过（`Finished :entry:default@UnitTestArkTS`），但随后在 Windows 本地测试运行器阶段挂起超过 65 s 无输出且未生成 `test_result.txt`，已主动终止并如实记录。本次仅替换 1920s GLB 资源、模型源码与 1920s 字符串文案，未修改任何 `.ets` 业务逻辑文件。

---

## 6. 硬约束核对与交付说明

- **顶层节点保留**：`body_frame`、`top_cover`、`typebar_basket`、`carriage_platen`、`keyboard`、`paper_sheet` 六个节点名与层级完全保留，真机点选与部件开关实测正常。
- **用户可见用词规范**：已核查本次改动/新增的模型源码、`preview.html`、`3d-detail-1920s-list.md` 与 `entry/src/main/resources/base/element/string.json` 第 121 行 `machine_info_1920s`，用户可见中文统一使用「字臂组」，禁用词清零；`string.json` 中另四台旧条目保留原状未触碰。
- **单台范围控制**：除 `1920s-upright` 外，其余四台模型、贴图与预览文件均未改动。
- **分支策略**：所有提交落于 `origin/3d-detail-1920s`，`main` 仍停留在基底 `405344e`，等 Kit 复核确认后由 Kit 合并。
- **如实备注缺口**：
  1. Windows 本地 `hvigorw` 单元测试 runner 在编译通过后无响应超时，未能重新生成 `test_result.txt`；
  2. 主仓非 Git 追踪目录 `D:\HarmonyAPP\carriagereturn\3d-models\export/` 中的 `export.html` 与 `export-glb.mjs` 已同步完成 UTF-8 对齐与 `--model-root` 修复，未纳入本次 App 仓库提交（工作树无 `export/` 目录）。
