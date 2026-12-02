/**
 * 回车 · 字体服务（第 0 批）。
 *
 * 薄封装：**复用启动注册循环的同一函数**（从 Index 原样搬入），不许另写一套注册逻辑。
 * 第 2 批字体导入只调 registerFromFile（私有目录动态注册），不复制本文件逻辑。
 */

import { UIContext } from '@ohos.arkui.UIContext';
import { text } from '@kit.ArkGraphics2D';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { FontSpec } from '../model/MachineCatalog';

const DOMAIN: number = 0x0000;
const TAG: string = 'FontService';

/** 注册结果：成功与失败的 familyName。 */
export interface FontRegisterResult {
  ok: string[];
  failed: string[];
}

/** 字体注册服务（薄封装，无状态）。 */
export class FontService {
  /**
   * 2026-12-03 字体批：已通过字体引擎（FontCollection.loadFontSync）加载的族名。
   * SDK 在 UIContext.registerFont 的注释里明确建议改用该 API 注册自定义字体；
   * 渲染侧只有确认加载成功的族名才直接使用，否则仍回落通用族（见 Index.genericFamilyFor）。
   */
  private static engineLoaded: Set<string> = new Set<string>();

  static isEngineLoaded(familyName: string): boolean {
    return FontService.engineLoaded.has(familyName);
  }

  /**
   * 用字体引擎注册随包字体（SDK 推荐通道）。
   * @returns 成功加载的族名数
   */
  static loadBundledViaEngine(fonts: FontSpec[]): number {
    let ok: number = 0;
    let fc: text.FontCollection | null = null;
    try {
      fc = text.FontCollection.getGlobalInstance();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'FontCollection.getGlobalInstance failed');
      return 0;
    }
    for (let i = 0; i < fonts.length; i++) {
      try {
        fc.loadFontSync(fonts[i].familyName, $rawfile(fonts[i].rawfile));
        FontService.engineLoaded.add(fonts[i].familyName);
        ok += 1;
        hilog.info(DOMAIN, TAG, 'loadFontSync ok %{public}s <- %{public}s',
          fonts[i].familyName, fonts[i].rawfile);
      } catch (e) {
        const err: BusinessError = e as BusinessError;
        hilog.error(DOMAIN, TAG, 'loadFontSync FAILED %{public}s code=%{public}s msg=%{public}s',
          fonts[i].familyName,
          err.code === undefined ? '' : err.code.toString(),
          err.message === undefined ? '' : err.message);
      }
    }
    hilog.info(DOMAIN, TAG, 'loadFontSync total=%{public}s ok=%{public}s',
      fonts.length.toString(), ok.toString());
    return ok;
  }
  /**
   * 注册随包字体（启动时调用一次）。原 Index 循环的逐项 try/catch 与日志口径保持不变。
   */
  static registerBundled(ui: UIContext, fonts: FontSpec[]): FontRegisterResult {
    const ok: string[] = [];
    const failed: string[] = [];
    for (let i = 0; i < fonts.length; i++) {
      try {
        ui.getFont().registerFont({
          familyName: fonts[i].familyName,
          familySrc: $rawfile(fonts[i].rawfile),
        });
        ok.push(fonts[i].familyName);
        hilog.info(DOMAIN, TAG, 'registerFont ok %{public}s <- %{public}s',
          fonts[i].familyName, fonts[i].rawfile);
      } catch (e) {
        failed.push(fonts[i].familyName);
        hilog.error(DOMAIN, TAG, 'registerFont FAILED %{public}s <- %{public}s',
          fonts[i].familyName, fonts[i].rawfile);
      }
    }
    hilog.info(DOMAIN, TAG, 'registerFont total=%{public}s failed=%{public}s',
      fonts.length.toString(), failed.length.toString());
    return { ok: ok, failed: failed };
  }

  /**
   * 从应用私有目录注册一个字体（第 2 批 F3 导入用；本批只留签名）。
   * @param ui UIContext（页面就绪后调用）
   * @param familyName 注册族名（导入时生成唯一名，避免与随包 17 款冲突）
   * @param filePath 沙箱绝对路径（FileHelper.copyToSandbox 的返回值）
   * @returns 是否注册成功；失败原文进 hilog，不抛
   */
  static registerFromFile(ui: UIContext, familyName: string, filePath: string): boolean {
    // 2026-12-03 字体批：先走字体引擎（SDK 推荐通道）；成功则以引擎加载为准
    try {
      text.FontCollection.getGlobalInstance().loadFontSync(familyName, 'file://' + filePath);
      FontService.engineLoaded.add(familyName);
      hilog.info(DOMAIN, TAG, 'loadFontSync private ok %{public}s <- %{public}s',
        familyName, filePath);
      return true;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.warn(DOMAIN, TAG, 'loadFontSync private FAILED %{public}s code=%{public}s msg=%{public}s',
        familyName,
        err.code === undefined ? '' : err.code.toString(),
        err.message === undefined ? '' : err.message);
    }
    try {
      ui.getFont().registerFont({
        familyName: familyName,
        familySrc: 'file://' + filePath,
      });
      hilog.info(DOMAIN, TAG, 'registerFont private ok %{public}s <- %{public}s',
        familyName, filePath);
      return true;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'registerFont private FAILED %{public}s code=%{public}s msg=%{public}s',
        familyName,
        err.code === undefined ? '' : err.code.toString(),
        err.message === undefined ? '' : err.message);
      return false;
    }
  }
}