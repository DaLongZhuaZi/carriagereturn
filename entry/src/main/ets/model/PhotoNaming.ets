/**
 * 照片插入 封面批：照片沙箱文件名生成（纯逻辑，零平台依赖，可本地单测）。
 *
 * 文件名唯一性（设计稿 §二 A1）：目标名＝`时间戳-4 位随机 hex-原名`。
 * 同一毫秒内同名两次选图由随机 hex 区分；仍冲突时由 FileHelper 换新后缀重试。
 */

/** 4 位小写随机 hex（0000–ffff）；不足 4 位左补零。 */
export function randomHex4(): string {
  const n: number = Math.floor(Math.random() * 65536);
  let s: string = n.toString(16);
  while (s.length < 4) {
    s = '0' + s;
  }
  return s;
}

/** 拼照片目标文件名：`<stampMs>-<hex4>-<原名>`。 */
export function photoFileName(stampMs: number, hex4: string, name: string): string {
  return stampMs.toString() + '-' + hex4 + '-' + name;
}
