# ⑥ 收藏展示图 7 张上机验真 — REPORT

- 分支：`verify/collection-images-7`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\verify-collection-images-7`）
- 基底：`origin/main` `344e746`（开工 `rev-parse HEAD` = `344e7468799b…`，一致）
- 性质：**只验真**，未改代码、未改资产、未动任何图
- 设备：平板 MLR-AL10（`192.168.5.133:42355`）、手机 ADA-AL00U（`2UCUT24724009680`）

## 1. 7 张图在仓核对

| 文件（`entry/src/main/resources/rawfile/machine/`） | 字节 | MD5 |
|---|---|---|
| 1960s-electric-front.jpg | 267,813 | 6CC72F6C560F954CEBBE200565783BA3 |
| 1930s-portable-keyboard.jpg | 461,038 | 40FC6B1877F16133D4ED32A6AAB13B82 |
| 1930s-portable-side.jpg | 297,379 | 2B685E2A106BE7B2A0919D1209DFBE99 |
| 1930s-portable-carriage.jpg | 282,443 | 377543A63FD6D1702F9C61D8F7B2EBEB |
| 2020s-modern-keyboard.jpg | 308,913 | 9E39B5E4CFCEEAB9BE95C9F9E6131D57 |
| 2020s-modern-carriage.jpg | 256,996 | C08CF16B9083B2C666EEF986CC4C5748 |
| 1920s-upright-keyboard.jpg | 401,070 | 394F26F1411BCE16C66AC3ADA8A05414 |

7 个文件全部存在，无缺失。

## 2. 构建与单测

- `assembleHap` **BUILD SUCCESSFUL**；signed HAP **136,514,248 B**。
- 单测：`tests 179 / pass 171 / fail 8`，与基线 179/171/8 同数、零新增（8 个失败均为既有长期失败，与 7 张图无关）。

## 3. 双机实拍与逐张核对

截图：平板 4797–4802，手机 4803–4808（`docs/shots/`）。

| 图 | 核对点 | 结果 | 截图 |
|---|---|---|---|
| 1960s-electric-front.jpg | 方帽、浅灰机身、红回车、电源线 | **PASS**：收藏卡上可见浅灰方形机、方键、右侧红色回车键、机身右后电源线 | 4797 / 4803 |
| 1930s-portable-keyboard.jpg | 深灰绿机身、骨白圆帽、象牙空格条、银空白铭牌、顶部字杆篮 | **PASS**：详情中部左图五项齐全 | 4799 / 4805 |
| 1930s-portable-side.jpg | 深灰绿侧面、象牙圆帽、字杆机构可见 | **PASS**：详情顶部图，侧面字杆机构清晰 | 4799 / 4805 |
| 1930s-portable-carriage.jpg | 深灰绿字车、旧纸、象牙帽、银空白铭牌 | **PASS**：详情中部右图，旧纸泛黄、字车深灰绿 | 4799 / 4805 |
| 2020s-modern-keyboard.jpg | 薄荷框、方冷灰帽、数字行 1–0、Q 行 QWERTYUIOP、Z 行 ZXCVBNM、红色方形 return、shift | **PASS**：五项全见；数字行 1–0 齐全，字母行无缺键 | 4802 / 4808 |
| 2020s-modern-carriage.jpg | 薄荷压纸辊、灰顶盖、纸上有字、无字杆篮 | **PASS**：压纸辊薄荷色、纸面带三行英文字、无字杆篮 | 4802 / 4808 |
| 1920s-upright-keyboard.jpg | 黑机身、象牙圆帽、象牙空格条、银空白铭牌、顶部字杆篮 | **PASS**：详情中部左图五项齐全 | 4798 / 4804 |

另外两机（1950s、1960s）详情页同结构、顶部与两张特写显示正常，无破图、无错机：1950s 4800 / 4806，1960s 4801 / 4807。

## 4. 观察

- 收藏页五卡在双机均完整显示，无破图、无错机、无空图。
- 详情页顶部 side 图 + 中部 keyboard／carriage 两张特写，双机布局一致。
- 2020s 详情卡标题是「现代薄荷」（不是「2020s 现代式」），脚本按标题定位时要用前者。

## 5. 未动项与已知限制

- 未改代码、未改资产、未动任何图；工作树只新增本报告、进度文件与截图。
- **2020s 整机 front 图仍是圆象牙帽**，与新 `2020s-modern-keyboard.jpg` 的方冷灰帽不一致——这是用户已知并同意暂不处理的事项（Kit 2026-12-02 说明），不在本批。
- 8 个单测失败为既有长期失败，与本批无关。

## 6. 提交

- 分支 `verify/collection-images-7`，基线 `344e746`；本报告与截图随分支提交。
