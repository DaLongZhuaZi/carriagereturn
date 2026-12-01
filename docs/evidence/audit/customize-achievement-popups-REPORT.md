# 成就弹窗全 app 检查批报告（customize/achievement-popups）

- 日期：2026-12-01
- 分支：`customize/achievement-popups`（base `origin/main` @ `70f4238`）
- 工作树：`D:\HarmonyAPP\carriagereturn\.worktrees\achievement-popups`
- 任务（用户 2026-12-01 原话）：检查 app 各处的成就弹窗——会不会没事乱弹、是不是有统一的动画、是不是只会弹出一次。
- 范围：只改成就弹窗相关代码与 `AchievementService` 弹窗排队逻辑。**未改**成就定义／判定条件（`model/AchievementDefs.ets`、`model/AchievementCore.ets` 一字未动）、机型解锁、打字页渲染。
- 截图号段：4549–4610（已核对仓内旧最大号为 4548；最终构建序列 4587–4610）。
- 基线：**未替换**。门图差异定位见 §6，基线是否重拍由批准人定。

## 1. 结论

1. **没有"没事乱弹"的路径了**：全 app 只有一处成就弹窗（Index 根部 AppDialog），只在
   `AchievementService.evaluate()` 判定到"从未落盘的成就"时入队；本次新增**场景闸门**——
   非打字机页（主页／卷宗／收藏／主题／设置／导出等）与启动引导／页面引导期间一律只入队不呈现，
   回到打字机页且装纸动画结束后再弹。冷启动不再弹任何成就（双机实测）。
2. **动画已统一**：单项与汇总共用同一个 `AppDialog`，入场统一为 D6 口径（200ms EaseOut 淡入）。
   修复了一个实际不一致：旧实现队列中第 2 条起内容直接替换、**没有入场动画**；现在用
   `presentKey` 让每一条（含队列换条）都重放同一条入场动画。
3. **同一成就只弹一次**：跨会话靠 `achieve.<id>` 持久位（判定→落盘→才入队），会话内靠队列 dedup；
   双机实测"首次触发弹一次→再触发不弹→冷启后仍不弹"。
4. 构建 `assembleHap` 成功；双机安装冷启，并在**最终构建**上完成触发／重复触发／无关操作／
   延后场景／队列逐条／冷启状态全序列实拍（4587–4610，脚本逐步 dump 断言）。
5. 单测 `179 tests / 170 pass / 9 fail`，9 个失败名与基底 `70f4238` 逐名相同，**零新增失败**；
   新增静态不变量审计脚本 `tools/achievement-popup-audit.mjs` 全部 PASS（不加入单测计数）。
6. 门图：最终构建 A/B 四区全部 **0.00%／max 0**；同会话"改动前源码构建"对照四区也全部
   **0.00%／max 0**，增量差异只剩系统状态栏（y<0.05H）。vs 存档基线有 0.06–0.34% 的会话级差异，
   在**未改代码的同会话构建上数字完全相同**，判定为会话级屏幕状态差、不是本批引入；基线未替换。

## 2. 全 app 成就弹窗盘点

### 2.1 唯一呈现入口

| 项 | 事实 |
|---|---|
| 弹窗实现 | `components/AppDialog.ets`（遮罩＋卡片 Stack 同层兄弟；点遮罩关、点卡片不关） |
| 挂载点 | `pages/Index.ets:5877-5888`，全 app 仅此一处，`visible = achNoticeKind.length > 0` |
| 内容 | `Index.achDialogBody()`（`Index.ets:4597`）——`kind='item'` 单项名＋说明；`kind='summary'` 迁移汇总 |
| 队列 | `AchievementService`：`queue: string[]`＋`summaryCount`，`pending()` 只给队首，`dismiss()` 消费一条 |
| 其它成就 UI | 收藏页成就列表／进度（只读展示，不弹）；打字机铭牌亮起 600ms（`plateGlow`，非弹窗） |

全仓检索：`AchievementService.pending()`／`dismiss()` 只在 `Index.ets` 出现；`achieve.<id>` 只在
`AchievementService.ets` 写入；不存在第二套成就弹窗或第二个动画实现。

### 2.2 判定/入队触发点（逐项）

> 判定纯函数未改。下表"呈现"列是本次场景闸门后的行为；"会不会乱弹"按"是否只在真实达成时出现"判定。

| # | 触发点 | 代码位置 | 判定时机 | 本次后的呈现 | 去重/次数 | 结论 |
|---|---|---|---|---|---|---|
| 1 | 打字停顿自动保存 | `scheduleSave()` 800ms → `flushSave()`（Index 4518/4524） | 停笔 800ms | 打字机页 → 立即弹 | 持久位＋队列 dedup | 正常主路径；不误弹 |
| 2 | 冷启动恢复三连 flush | `aboutToAppear` 1517/1518/1520 → `applyMachine/applyPaper/applyRibbon` → `flushSave()` 2627/2649/2662 | 每次冷启 | top=home → **只入队不弹**；进打字机页后补弹 | 同左 | **修复点**：旧实现可能在启动时弹；双机 3s/8s 均无弹窗（4559/4560、4573/4574） |
| 3 | 主题页换机 / 收藏详情"设为当前机器" | 5403 / 5499 → `applyMachine` → `flushSave` 2627 | 用户切机 | 主题／收藏详情 → 延后 | 同左 | 切机本身不产生成就；只可能揭示已达成但未落盘的旧成就，不误弹 |
| 4 | 主题页换纸 | 5407 → `applyPaper(k,true)` → `flushSave` 2649 | 用户换纸 | 主题页 → 延后（4555/4569 无弹窗）；回打字机弹（4556/4570） | 同左 | 正常；场景延后实测 |
| 5 | 打字页 ↻ 键换纸 | `cyclePaper()` 4881 → 4886 | 用户换纸 | 打字机页 → 立即弹 | 同左 | 正常 |
| 6 | 打字页顶盖色带拨片 / 主题页换色带 | 1731 / 5411 → `applyRibbon(k,true)` → `flushSave` 2662 | 用户换色带 | 打字页立即；主题页延后（4571） | 同左 | 正常 |
| 7 | 打字页字体条轮换 | `cycleFont()` 3545 → `flushSave` 3562 | 点字体条 | 打字机页 → 立即弹（4551/4565） | 同左 | 本次双机主实测路径 |
| 8 | 主题页选字体 | `onPickFont` 5415 → `flushSave` 5428 | 主题页点字体 | 主题页 → 延后 | 同左 | 正常 |
| 9 | 字体管理页"应用到当前机" | `onApplyFamily`（Index 5437 附近）只 `recordEvent(FONT_CHANGED)`，**不 flush/evaluate** | 不立即判定 | 下一次保存边界（打字停顿/导出）才判 | 同左 | **已知延迟**：不算乱弹（真实达成），但反馈会晚；本批未改判定边界（设计稿 §3 限定保存/导出边界） |
| 10 | 导出流程开始 | `prepareExport()` 2457 → `flushSave` 2487 | 进导出页前 | top=export → 延后 | 同左 | 不在导出流程中打断 |
| 11 | 出纸槽直出 | `directExport()` → `evaluate()` 3624 | 导出成功 | 打字机页 → 立即弹 | 同左 | 正常 |
| 12 | 导出页保存 | `onSaved` 5781 | 导出保存完成 | top=export → 延后 | 同左 | 不打断分享/导出 |
| 13 | 导出页分享 | `onShared` 5788 | 分享面板调起 | top=export → 延后 | 同左 | 同上 |
| 14 | 设置页改每日目标 | `setDailyGoal` 不 evaluate | 不立即判定 | 下一次保存边界补判 | 同左 | 已知延迟，同上 |
| 15 | 迁移追认汇总 | `AchievementService.evaluate()` 迁移分支 115–144 | 首次评估且已有达成 | 只弹**一条**汇总（不逐项）；top=home 时延后到打字机页 | `achieve.migrated` 持久位，一次 | 真机不可构造（需要"已有统计＋migrated=false"，无沙箱写权限）；代码路径未改，仅受场景闸门约束 |

**结论**：弹窗不会因为"打开页面／冷启动／引导／导出流程／无关点击"出现；只会因为某项成就**首次真实达成**而入队，
且只在打字机页呈现。`docs_10` 的判定口径是"保存次数"（每次 800ms 自动保存都 +1，不是不同文档数），
属既有成就定义问题，本批**未改**，列入已知限制（§8）。

### 2.3 三个问题的直接回答

| 用户问题 | 结论 | 证据 |
|---|---|---|
| 会不会没事乱弹？ | 不会：无真实新达成就不入队；新增场景闸门后，非打字机页/引导中只排队不弹；冷启动不弹；同一时刻只弹一条 | 双机 4551–4558、4565–4572；hilog `popup defer top=customize`；冷启 4559/4560、4573/4574 |
| 是不是有统一的动画？ | 是：全 app 唯一实现 AppDialog，单项/汇总同一动画（200ms EaseOut）；队列换条也重放同一动画（本次修复） | `AppDialog.ets:20/46-56`；`Index.ets:5880 presentKey`；hilog `seq=1→2→3` |
| 是不是只会弹出一次？ | 是：`achieve.<id>` 先落盘再入队；同会话队列 dedup；双机重复触发不再弹、冷启后不弹 | 4551→4553、4565→4567；冷启 4561/4575；收藏页 3/14（4562/4576） |

## 3. 设计稿（本批落地口径）

### 规则 ①：不该弹的场景一律不弹

- **呈现场景（白名单）**：`navStack` 栈顶 = `typewriter`（打字机页），且启动引导 `onboardingVisible=false`、
  页面引导 `guideVisible=false`，且当前没有成就弹窗正在显示。
- **只入队不呈现（黑名单）**：主页、卷宗页、卷宗内页、文档视图、收藏页、收藏详情、主题页、字体管理、
  纸张自定义、设置页、拼音设置、导出页、回收站，以及启动引导／页面引导期间。
- **冷启动**：`evaluate()` 照常判定落盘，但不呈现；用户进入打字机页、装纸动画（600ms）结束后
  700ms 再检查队列补弹。
- **引导优先**：引导中不抢焦点、**不再强制关闭引导**（旧"成就弹窗出现就先 closePageGuide"行为作废）；
  引导关闭后补一次。
- **同一时刻只弹一条**：队列 FIFO（成就表顺序），关掉当前条才弹下一条；绝不叠弹窗。
- **无关操作**：不判定、不入队、不呈现（打开页面、点纸面、改音量等）。
- **去重**：入队前 `queue.indexOf(id)` 检查；同一成就不会在同一队列里出现两次。

### 规则 ②：全 app 用同一套弹窗动画

- 唯一实现 `AppDialog`：全屏遮罩 `rgba(0,0,0,0.6)`＋320vp 卡片＋D6 入场（200ms EaseOut 淡入）。
- 单项与汇总共享同一组件、同一动画；**队列换下一条时通过 `presentKey` 重放同一条入场动画**。
- 弹窗内容（`achDialogBody`）禁止自带 `.animation()` / `.transition()`；由静态审计脚本守护。
- 本次将 AppDialog 的隐式 `.animation()` 改为显式 `animateTo`，动画参数不变（其他弹窗观感不变），
  目的仅是让"同一可见期内换内容"能干净重放，不会先播一次淡出。

### 规则 ③：同一成就只弹一次，重复达成不再弹

- 判定得到 `achieved` 集合后，只对 `!isAchieved(id)` 的项：先 `appPreferences.setBool(achieve.<id>, true)` 落盘，
  再入队。持久位跨会话，次日快照归零/删除文档都不回退。
- 会话内二次入队被 dedup 拦掉。
- 关闭即消费：`dismiss()` 移出队首；汇总条清零。
- 语义是 **at-most-once**：先落盘后弹窗，进程若在弹窗前/未消费时被杀，该成就以后也不会重弹（宁可不弹，不可重弹）。

## 4. 实现改动清单

| 文件 | 改动 |
|---|---|
| `entry/src/main/ets/components/AppDialog.ets` | 新增 `presentKey`（@Watch 重放入场）；入场改显式 `animateTo({duration:200, curve:EaseOut})`，删除卡片上的隐式 `.animation()`；其他调用方零改动（缺省 `presentKey=''`，观感不变） |
| `entry/src/main/ets/services/AchievementService.ets` | 新增 `enqueue()`：同一 id 队列内去重＋入队日志；`dismiss()` 增加消费日志；判定/阈值/成就表未动 |
| `entry/src/main/ets/pages/Index.ets` | 新增 `achieveSceneAllowed()`（仅打字机页、非引导）；`refreshAchieveNotice()` 场景延后（保留队列）＋仅内容真换条时 `achNoticeSeq++`＋铭牌只对新条亮；`syncFromStack()` 进入打字机页安排 700ms 延迟检查、离开取消；`closePageGuide()/closeOnboarding()` 关闭后补检查；成就 AppDialog 传 `presentKey`；`aboutToDisappear` 清定时器 |
| `tools/achievement-popup-audit.mjs` | 新增：源码不变量审计（单一弹窗／统一动画参数／场景闸门／dedup／持久位单一写者）；17 项全 PASS |
| `tools/_ach_popup.py` | 新增：本批双机 dump／点击／截图／hilog 辅助（只用 `uitest uiInput`，本机无 `input`） |
| `docs/shots/4549–4586` | 本批双机证据截图（38 张） |
| `docs/evidence/audit/achievement-popup-*.txt` | 门图、单测、静态审计、hilog 证据 |

未改：`model/AchievementDefs.ets`、`model/AchievementCore.ets`、`StatsService` 判定口径、机型解锁、打字页渲染、
`docs/成就体系设计.md` 与 AGENTS 基线表（基线未替换）。

## 5. 双机实拍与验证

设备：平板 MLR-AL10 `192.168.5.133:42355`（1600×2560）／手机 ADA-AL00U `2UCUT24724009680`（1224×2776）。
开工前双机 `power-shell timeout -o 2147483647`＋`wakeup`＋`setmode 602`；安装新构建后 `bm clean -d`
得到干净态（空纸、默认 1920s、Courier Prime、灯开暖光），跳过启动引导后进入打字机页。

### 5.1 最终构建完整序列（两机同流程，脚本逐步 dump 断言）

驱动脚本（临时，不提交）按同一流程跑两机；每一步除截图外都 `uitest dumpLayout` 断言
"有/无 成就达成＋知道了"。完整 stdout 见 `achievement-popup-final-sequence.txt`。

1. **触发一次**：点打字页字体条（`cycleFont`）→ `font_1` 首次达成 → 弹窗出现一次
   （平板 4587／手机 4599；断言"成就达成／换过字体 1 次／知道了"）。
2. **关闭后**：点"知道了" → 无弹窗残留（4588／4600）。
3. **重复触发**：再点字体条 → 无弹窗（4589／4601）；清空日志后无任何 `achieved`/`popup` 行。
4. **无关操作**：点纸面空白 → 无弹窗（4590／4602）。
5. **场景闸门／延后**：回主页→主题页换纸（paper_2）、换色带（ribbon_1）→ 主题页内**无弹窗**，
   hilog `achieve popup defer ... top=customize`（4591／4603）；回主页→继续写作→打字机页，
   装纸结束后依次弹 paper_2（4592／4604）→ 关闭→ ribbon_1（4593／4605，`seq` 2→3 重放入场）。
6. **全部关闭**：无弹窗残留（4594／4606）。
7. **冷启后状态**：force-stop → start，3s/8s 首页均无弹窗（4595/4596、4607/4608）；
   进打字机页仍无弹窗（4597／4609）；收藏页成就计数 3/14（4598／4610），证明达成态已持久化、未重弹。
8. **最终构建 paper_4 附加复验**：主题页换纸触发 paper_4 → 主题页内无弹窗（4579／4581）→
   回打字机页弹出（4580／4582）；完整 show/dismiss hilog 见 `achievement-popup-hilog.txt`。

> 动画时序无法用 `screenCap` 取证（单帧 400–500ms 量级 > 200ms 动画窗口，见 AGENTS「动画取证的工具边界」）；
> 统一动画由代码（唯一 animateTo 参数）＋ hilog `seq` 递增证明，逐帧观感需用户录屏确认。
> 中间构建（最终一次重建前）的双机序列 4549–4576 仍保留为对照；最终重建仅调整 `achieveRev`
> 自增位置（不参与渲染），关键链路已在最终构建上用 4587–4610＋4579–4582 全部复验。

### 5.2 证据截图索引

**最终构建（交付口径）**

| 编号 | 内容 |
|---|---|
| 4587 | 平板 font_1 弹窗（首次触发） |
| 4588 | 平板关闭后（无弹窗） |
| 4589 | 平板重复点字体条（同成就，不弹） |
| 4590 | 平板点纸面空白（无关操作，不弹） |
| 4591 | 平板主题页换纸/换色带（延后，无弹窗） |
| 4592 | 平板回打字机页 paper_2 弹窗 |
| 4593 | 平板关闭 paper_2 → ribbon_1 弹窗（队列重放） |
| 4594 | 平板全部关闭（无弹窗） |
| 4595／4596 | 平板冷启 3s／8s 首页（无弹窗） |
| 4597 | 平板冷启后进打字机（无弹窗） |
| 4598 | 平板收藏页 3/14 |
| 4599 | 手机 font_1 弹窗 |
| 4600 | 手机关闭后 |
| 4601 | 手机重复点字体条（不弹） |
| 4602 | 手机点纸面空白（不弹） |
| 4603 | 手机主题页换纸/换色带（延后） |
| 4604 | 手机回打字机页 paper_2 弹窗 |
| 4605 | 手机 ribbon_1 弹窗（队列重放） |
| 4606 | 手机全部关闭 |
| 4607／4608 | 手机冷启 3s／8s 首页（无弹窗） |
| 4609 | 手机冷启后进打字机（无弹窗） |
| 4610 | 手机收藏页 3/14 |
| 4579／4580 | 平板主题页 paper_4 延后／回打字机页弹出（最终构建） |
| 4581／4582 | 手机主题页 paper_4 延后／回打字机页弹出（最终构建） |
| 4583／4584 | 平板门图 A／B（最终构建） |
| 4585／4586 | 手机门图 A／B（最终构建） |
| 4577／4578 | 同会话"改动前源码构建"帧（平板／手机；门图增量对照用） |

**中间构建对照与早期门图**

| 编号 | 内容 |
|---|---|
| 4549／4550 | 平板门图 A／B（空纸、默认态；A/B 四区 0.00%） |
| 4551–4558 | 平板触发／重复／无关／延后／队列重放／关闭 |
| 4559–4562 | 平板冷启 3s/8s、进打字机、收藏页 3/14 |
| 4563／4564 | 手机门图 A／B |
| 4565–4572 | 手机触发／重复／无关／延后／队列重放／关闭 |
| 4573–4576 | 手机冷启 3s/8s、进打字机、收藏页 3/14 |

### 5.3 hilog 关键行

全文见 `achievement-popup-hilog.txt` 与 `achievement-popup-final-sequence.txt`。

```
achieve font_1 reached / achieve queue + id=font_1 depth=1
achieve popup show kind=item id=font_1 count=0 seq=1
achieve paper_2 reached / achieve queue + id=paper_2 depth=1
achieve popup defer kind=item id=paper_2 top=customize
achieve popup show kind=item id=paper_2 count=0 seq=2
achieve popup dismiss id=paper_2 remaining=1
achieve popup show kind=item id=ribbon_1 count=0 seq=3
achieve popup refresh kind=item id=ribbon_1 (no replay)
achieve popup dismiss id=ribbon_1 remaining=0
```

最终构建 paper_4 复验（in `achievement-popup-hilog.txt`）：

```
achieve paper_4 reached / achieve queue + id=paper_4 depth=1
achieve popup defer kind=item id=paper_4 top=customize
achieve popup show kind=item id=paper_4 count=0 seq=1
achieve popup dismiss id=paper_4 remaining=0
```

## 6. 门图 A/B 与增量差异

工具 `tools/gate-compare.py`（阈值 30；四区 keyboard／frame_left／frame_mid／frame_right，要求全部 0.00%）。
基线未替换。

| 比对 | 平板 | 手机 |
|---|---|---|
| 最终构建 A/B 静止（4583 vs 4584／4585 vs 4586） | 四区 **0.00%／max 0** | 四区 **0.00%／max 0** |
| 最终构建 vs 同会话"改动前源码构建"（4583 vs 4577／4585 vs 4578） | 四区 **0.00%／max 0**；全图 >30 像素 609 个，全部在状态栏 y56–83；逐像素相同 99.973% | 四区 **0.00%／max 0**；全图 >30 像素 1,464 个，全部在状态栏 y68–108；逐像素相同 99.926% |
| vs 存档基线（3578／3579） | keyboard 0.10%／69，frame_left 0.06%／61，frame_mid 0.14%／59，frame_right 0.11%／78 | 0.13%／84，0.13%／69，0.34%／72，0.18%／70 |

**增量定位**：本批改动对四区增量为 0（max 0）；同会话四区外唯一差异是系统状态栏（时钟/网速），
不在门图区域。**vs 存档基线的 0.06–0.34% 不是本批引入**：用 `git archive HEAD`（70f4238，改动前源码）
在同一 worktree 临时重建、同会话同状态拍摄的 4577／4578，与存档基线比对得到**逐项完全相同的超阈像素数**
（平板 1495/175/415/340；手机 1631/325/874/434），frame_left 均值也与最终构建逐项相同
（平板 57.81,53.13,44.29 → 58.45,53.12,44.28；手机 50.96,47.45,41.64 → 51.69,47.52,41.58，均为会话级轻微抬升）。
按 AGENTS「基线更新仪式」，本批不自行重拍，是否更新基线由批准人确认。

## 7. 构建与单测

- 依赖：`ohpm install --all`（缓存命中）。
- 构建：`hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap`
  （`DEVECO_SDK_HOME=G:\DevEco Studio 26\DevEco Studio\sdk`）→ **BUILD SUCCESSFUL**；
  产物 `entry/build/default/outputs/default/entry-default-signed.hap`，140,754,406 B；双机 `install -r` 成功。
- 单测：`node --experimental-strip-types --test tools/tests/*.mjs` → **179 tests / 170 pass / 9 fail**；
  与基底 `70f4238` 实跑（本 worktree 改动前）**失败名逐名相同，零新增失败**（证据 `achievement-popup-tests.txt`）。
- 静态审计：`node tools/achievement-popup-audit.mjs` → **17 项全 PASS**（证据 `achievement-popup-static-audit.txt`），
  覆盖单一弹窗实现、唯一动画参数、presentKey、场景闸门、队列 dedup、持久位单一写者、evaluate 调用点盘点。

## 8. 已知限制与如实报缺

1. **队列只在内存**：待弹队列不落盘。若进程在"已判定落盘、弹窗尚未消费"之间被杀，剩余通知本会话丢失；
   但因为 `achieve.<id>` 已落盘，之后**也不会重弹**（at-most-once）。如需 exactly-once 呈现，需新增持久队列，
   本批未做（避免改 prefs 键表与迁移面）。
2. **迁移汇总（summary）真机不可构造**：需要"已有达成统计＋`achieve.migrated=false`"，无沙箱写权限无法构造；
   代码路径未改，仅受场景闸门约束（冷启入队、进打字机页补弹）。与核查①-10 的 A205 结论一致。
3. **动画逐帧未验**：`uitest screenCap` 单帧约 400–500ms，大于 200ms 动画窗口；按 AGENTS 须由用户录屏做逐帧确认。
   本批以"唯一 animateTo 参数＋seq 递增＋代码审查"证明统一与重放。
4. **`docs_10`（卷帙初成）口径是保存次数**：每次 800ms 自动保存都计 1 次，不是不同文档数；属既有成就定义，
   本批明确未改。另：字体管理页"应用字体"与设置页改每日目标不立即 evaluate，成就反馈会延后到下一次保存边界。
5. **场景白名单选了"仅打字机页"**：换纸/换色带/字体等成就若在主题页达成，会延后到回到打字机页才弹。
   这是按"不该弹的场景一律不弹"做的产品口径；若批准人希望主题页内即时反馈，只需把该页加入白名单。
6. **`onPlateTap()` 是死代码**（铭牌点按未接线，`achieveRev > 0 → 收藏页` 的入口不存在）；本批只记录，不修。
7. **真机数值/截图均来自本 worktree 构建**，沙箱无法独立复现；设备当前状态已 bm clean（两机均在打字机页、空纸、默认态）。

## 9. 证据索引

| 证据 | 内容 |
|---|---|
| `docs/evidence/audit/achievement-popup-tests.txt` | 单测 179/170/9 与 9 个失败名 |
| `docs/evidence/audit/achievement-popup-final-sequence.txt` | 最终构建双机完整序列 stdout（逐步 dump 断言） |
| `docs/evidence/audit/achievement-popup-static-audit.txt` | 静态审计 17 项 PASS＋evaluate 调用点盘点 |
| `docs/evidence/audit/achievement-popup-gate.txt` | 门图 A/B、同会话改动前构建对照、vs 存档基线 |
| `docs/evidence/audit/achievement-popup-hilog.txt` | 双机 hilog 摘录（defer/show/dismiss/seq） |
| `docs/shots/4549–4586` | 双机实拍 38 张（见 §5.2） |
| `tools/achievement-popup-audit.mjs` | 可重复运行的源码不变量审计 |
| `tools/_ach_popup.py` | 双机取证脚本（dump/click/shot/log） |

## 10. 复现命令

```powershell
$env:DEVECO_SDK_HOME='G:\DevEco Studio 26\DevEco Studio\sdk'
ohpm install --all
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap
hdc -t 192.168.5.133:42355 install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc -t 2UCUT24724009680 install -r entry/build/default/outputs/default/entry-default-signed.hap

node --experimental-strip-types --test tools/tests/*.mjs
node tools/achievement-popup-audit.mjs

# 门图（最终构建 A/B）
python tools/gate-compare.py docs/shots/4583_achpopup_tablet_gate_a_final_build.png docs/shots/4584_achpopup_tablet_gate_b_final_build.png
python tools/gate-compare.py docs/shots/4585_achpopup_phone_gate_a_final_build.png docs/shots/4586_achpopup_phone_gate_b_final_build.png
# 增量对照（同会话改动前构建）
python tools/gate-compare.py docs/shots/4577_achpopup_tablet_prechangebuild_same_session.png docs/shots/4583_achpopup_tablet_gate_a_final_build.png
python tools/gate-compare.py docs/shots/4578_achpopup_phone_prechangebuild_same_session.png docs/shots/4585_achpopup_phone_gate_a_final_build.png
```

> 双机操作前先 `power-shell timeout -o 2147483647`／`wakeup`／`setmode 602`；点击前用 dump 确认 App 在前台。
