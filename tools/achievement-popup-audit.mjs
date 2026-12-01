#!/usr/bin/env node
/**
 * 成就弹窗统一批（2026-12-01）静态审计脚本。
 *
 * 与 tools/tests/*.mjs 分开：本脚本只做源码不变量检查，不加入单测计数
 * （任务口径要求 `node --experimental-strip-types --test tools/tests/*.mjs` 仍为 179 项）。
 *
 * 运行：node tools/achievement-popup-audit.mjs
 * 输出：每条一行 PASS/FAIL；有任何 FAIL 退出码 1。
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.dirname(here);
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const lines = (p) => read(p).split(/\r?\n/);

const SERVICE = 'entry/src/main/ets/services/AchievementService.ets';
const INDEX = 'entry/src/main/ets/pages/Index.ets';
const DIALOG = 'entry/src/main/ets/components/AppDialog.ets';

let failed = 0;
function check(name, ok, detail = '') {
  if (ok) {
    console.log(`PASS  ${name}`);
  } else {
    failed += 1;
    console.log(`FAIL  ${name}${detail ? ' :: ' + detail : ''}`);
  }
}

/** 统计子串出现次数。 */
function count(hay, needle) {
  let n = 0;
  let i = 0;
  while (true) {
    const j = hay.indexOf(needle, i);
    if (j < 0) { return n; }
    n += 1;
    i = j + needle.length;
  }
}

/** 取函数体（从签名起，按大括号配平；够用即可）。 */
function blockOf(src, signature) {
  const start = src.indexOf(signature);
  if (start < 0) { return ''; }
  const open = src.indexOf('{', start);
  if (open < 0) { return ''; }
  let depth = 0;
  for (let i = open; i < src.length; i++) {
    if (src[i] === '{') { depth += 1; }
    if (src[i] === '}') {
      depth -= 1;
      if (depth === 0) { return src.slice(start, i + 1); }
    }
  }
  return src.slice(start);
}

const service = read(SERVICE);
const index = read(INDEX);
const dialog = read(DIALOG);
const allEts = [];
(function walk(dir) {
  for (const ent of fs.readdirSync(path.join(root, dir), { withFileTypes: true })) {
    const rel = dir + '/' + ent.name;
    if (ent.isDirectory()) { walk(rel); }
    else if (ent.name.endsWith('.ets')) { allEts.push(rel); }
  }
})('entry/src/main/ets');

// ---- 1. 单一弹窗实现 -------------------------------------------------------
check('Index 只有一处成就弹窗（achDialogBody 只被 AppDialog content 引用一次）',
  count(index, 'this.achDialogBody()') === 1,
  `count=${count(index, 'this.achDialogBody()')}`);
check('成就弹窗内容由 AppDialog 承载（且在本仓唯一成就弹窗调用点）',
  count(index, 'AppDialog({') >= 1 &&
  /AppDialog\(\{\s*visible: this\.achNoticeKind\.length > 0,[\s\S]*?content: \(\): void => \{ this\.achDialogBody\(\) \}/.test(index));
check('成就弹窗内容自身不带独立动画（动画统一由 AppDialog 播）',
  !/\.animation\s*\(/.test(blockOf(index, 'achDialogBody()')) &&
  !/\.transition\s*\(/.test(blockOf(index, 'achDialogBody()')));

// ---- 2. 统一入场动画 + 队列重放 -------------------------------------------
check('AppDialog 只有一个入场动画参数（200ms / EaseOut，D6 口径）',
  count(dialog, 'duration: 200, curve: Curve.EaseOut') === 1,
  `count=${count(dialog, 'duration: 200, curve: Curve.EaseOut')}`);
check('AppDialog 不再使用隐式 .animation()（重放会互相打断）',
  !/\.animation\s*\(\s*\{/.test(dialog));
check('AppDialog 支持 presentKey 重放入场动画', /@Prop @Watch\('onPresentKey'\)/.test(dialog) &&
  /onPresentKey\(\): void/.test(dialog));
check('Index 成就弹窗传入 presentKey', /presentKey: 'ach-' \+ this\.achNoticeSeq\.toString\(\)/.test(index));
check('Index 只在内容真的换一条时自增 achNoticeSeq', /const changed: boolean =/.test(index) &&
  /if \(changed\) \{\s*this\.achNoticeSeq = this\.achNoticeSeq \+ 1;/.test(index));

// ---- 3. 场景闸门 -----------------------------------------------------------
check('Index 有呈现场景闸门（非打字机页不弹）', /private achieveSceneAllowed\(\): boolean/.test(index) &&
  /return top === 'typewriter';/.test(index));
check('Index 在引导中延后呈现', /this\.onboardingVisible \|\| this\.guideVisible/.test(blockOf(index, 'private achieveSceneAllowed(): boolean')));
check('延时呈现只在进入打字机页后安排（等装纸动画）',
  /scheduleAchieveNoticeCheck\(\)/.test(blockOf(index, 'private syncFromStack(): void')) &&
  /700\)/.test(blockOf(index, 'private scheduleAchieveNoticeCheck(): void')));
check('呈现被延后时保留队列（不 dismiss、不清 queue）',
  !/AchievementService\.(dismiss|clearQueue)\(\)/.test(blockOf(index, 'private refreshAchieveNotice(): void')) &&
  /achieve popup defer/.test(blockOf(index, 'private refreshAchieveNotice(): void')));

// ---- 4. 只弹一次（跨会话） -------------------------------------------------
const enqueueBody = blockOf(service, 'private static enqueue(id: string): void');
check('AchievementService 队列入队有去重守卫', /queue\.indexOf\(id\) >= 0/.test(enqueueBody));
check('evaluate 只通过 enqueue 入队（无直接 queue.push）',
  /AchievementService\.enqueue\(fresh\[i\]\)/.test(service) &&
  count(service, 'queue.push(') === 1,
  `queue.push count=${count(service, 'queue.push(')}`);
check('达成状态先持久化再入队（achieve.<id> 只在未达成时写）',
  /if \(!AchievementService\.isAchieved\(id\)\) \{[\s\S]*?appPreferences\.setBool\(PrefKeys\.achieve\(id\), true\);[\s\S]*?fresh\.push\(id\);/.test(service));
check('全仓只有 AchievementService 写 achieve 持久位',
  allEts.filter((p) => /PrefKeys\.achieve\(/.test(read(p))).length === 1);
check('全仓只有 AchievementService 提供弹窗队列（pending/dismiss）',
  allEts.filter((p) => /AchievementService\.(pending|dismiss)\(/.test(read(p)))
    .every((p) => p === INDEX),
  allEts.filter((p) => /AchievementService\.(pending|dismiss)\(/.test(read(p))).join(','));

// ---- 5. 触发点盘点（打印，供 REPORT 引用） ---------------------------------
console.log('\n--- AchievementService.evaluate() 调用点（自动盘点）---');
for (const p of allEts) {
  const src = read(p);
  if (!src.includes('AchievementService.evaluate()')) { continue; }
  const ls = src.split(/\r?\n/);
  for (let i = 0; i < ls.length; i++) {
    if (!ls[i].includes('AchievementService.evaluate()')) { continue; }
    let owner = '(顶层)';
    for (let k = i; k >= 0 && k >= i - 80; k--) {
      const m = ls[k].match(/^\s*(?:private\s+|public\s+)?(?:async\s+)?([A-Za-z_][\w]*)\s*\([^;]*\)\s*(?::\s*[^{]+)?\s*\{/);
      if (m && !['if', 'for', 'while', 'switch', 'catch'].includes(m[1])) { owner = m[1]; break; }
      const cb = ls[k].match(/^\s*on([A-Z][\w]*)\s*:\s*\(/);
      if (cb) { owner = 'on' + cb[1]; break; }
    }
    console.log(`${p}:${i + 1}  in ${owner}  | ${ls[i].trim()}`);
  }
}

console.log(`\n${failed === 0 ? 'ALL PASS' : failed + ' FAIL'}`);
process.exit(failed === 0 ? 0 : 1);
