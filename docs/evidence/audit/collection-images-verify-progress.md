# ⑥ 收藏展示图 7 张上机验真 — 进度

- 分支：`verify/collection-images-7`（工作树 `D:\HarmonyAPP\carriagereturn\.worktrees\verify-collection-images-7`）
- 基底：`origin/main` `344e746`（开工 `rev-parse HEAD` = `344e7468799b…`，一致）
- 性质：只验真，不改代码、不改资产

## 阶段 1：基底与 7 张图在仓核对（2026-12-02）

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

## 阶段 2：构建与单测（2026-12-02）

- assembleHap BUILD SUCCESSFUL；signed HAP 136,514,248 B。
- 单测：tests 179、pass 171、fail 8，与基线 179/171/8 同数、零新增（8 个失败均为既有长期失败，与 7 张图无关）。

## 阶段 3：双机实拍（2026-12-02）

- 平板先：4797 收藏页五卡；4798–4802 五机详情（1920s/1930s/1950s/1960s/2020s）。
- 手机后：4803 收藏页五卡；4804–4808 五机详情。
- 详情页结构：顶部 side 图、中部 keyboard 与 carriage 两张特写。
- 注意：2020s 详情卡标题是「现代薄荷」，不是「2020s 现代式」；按标题定位要用前者。