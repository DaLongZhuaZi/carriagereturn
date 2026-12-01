// 零件机型严格对应批（parts/model-map）静态检查（2026-12-02）
// 用法：node --experimental-strip-types tools/check-part-model-map.mjs
// 说明：PartVariants.ets 是纯数据模块（无运行时 import），复制成 .ts 后由 Node 类型剥离直接加载。
// 本脚本不进 tools/tests/*.mjs 的 179 项单测计数，作为本批独立的登记完整性证据。
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.dirname(here);
const srcPath = path.join(root, 'entry/src/main/ets/model/PartVariants.ets');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'partmap-'));
const tsPath = path.join(tmp, 'PartVariants.ts');
fs.copyFileSync(srcPath, tsPath);
const V = await import('file://' + tsPath.replace(/\\/g, '/'));

const failures = [];
function check(name, fn) {
  try {
    fn();
    console.log('PASS', name);
  } catch (e) {
    failures.push(name + ': ' + e.message);
    console.log('FAIL', name, '—', e.message);
  }
}

const M = V.PART_MACHINES;
check('五机登记顺序与数量', () => {
  assert.deepEqual(M, ['1920s-upright', '1930s-portable', '1950s-streamlined', '1960s-electric', '2020s-modern']);
});
check('八件登记', () => {
  assert.equal(V.PART_VARIANTS.length, 8);
  assert.deepEqual(V.PART_VARIANTS.map((s) => s.part), [
    'paper-panel', 'key-grid', 'function-row', 'ruler', 'strike-guide', 'lever', 'body-panel', 'ribbon-strip',
  ]);
});
check('partRegistryIssues 为空（五机 defaults/available 全显式、default ∈ available、available ⊆ values）', () => {
  assert.deepEqual(V.partRegistryIssues(), []);
});
check('scope：key-grid/body-panel = native，其余六件 = universal', () => {
  const scope = Object.fromEntries(V.PART_VARIANTS.map((s) => [s.part, s.scope]));
  assert.equal(scope['key-grid'], 'native');
  assert.equal(scope['body-panel'], 'native');
  for (const p of ['paper-panel', 'function-row', 'ruler', 'strike-guide', 'lever', 'ribbon-strip']) {
    assert.equal(scope[p], 'universal', p);
  }
});
check('key-grid：五机各仅本机 cap3d 值、缺省同值', () => {
  const s = V.PART_VARIANTS.find((x) => x.part === 'key-grid');
  assert.deepEqual(s.values, ['cap3d-1920s', 'cap3d-1930s', 'cap3d-1950s', 'cap3d-1960s', 'cap3d-2020s']);
  for (const m of M) {
    const slug = m.slice(0, 5);
    assert.deepEqual(V.availableVariants('key-grid', m), ['cap3d-' + slug], m);
    assert.equal(V.defaultVariant('key-grid', m), 'cap3d-' + slug, m);
  }
});
check('body-panel：五机各仅本机原生涂装', () => {
  const want = {
    '1920s-upright': '1920s-black', '1930s-portable': '1930s-grey', '1950s-streamlined': '1950s-cream',
    '1960s-electric': '1960s-lightgrey', '2020s-modern': '2020s-mint',
  };
  for (const m of M) {
    assert.deepEqual(V.availableVariants('body-panel', m), [want[m]], m);
    assert.equal(V.defaultVariant('body-panel', m), want[m], m);
  }
});
check('六件通用件：五机逐机显式 = 全值域', () => {
  for (const p of ['paper-panel', 'function-row', 'ruler', 'strike-guide', 'lever', 'ribbon-strip']) {
    const s = V.PART_VARIANTS.find((x) => x.part === p);
    for (const m of M) {
      assert.deepEqual(V.availableVariants(p, m), s.values.slice(), p + '@' + m);
      assert.equal(V.defaultVariant(p, m), s.defaults[m], p + '@' + m);
    }
  }
});
check('无隐式回落：未知机型/未知件返回空', () => {
  assert.deepEqual(V.availableVariants('paper-panel', 'unknown'), []);
  assert.equal(V.defaultVariant('key-grid', 'unknown'), '');
  assert.equal(V.bodySlugOfVariant('unknown'), '');
  assert.equal(V.bodyColorOfVariant('unknown'), '');
});
check('partSetOf/partSetProgress：五机均 8/8，未知机 0', () => {
  for (const m of M) {
    assert.equal(V.partSetOf(m).length, 8, m);
    assert.equal(V.partSetProgress(m), 1, m);
  }
  assert.equal(V.partSetOf('unknown').length, 0);
  assert.equal(V.partSetProgress('unknown'), 0);
});
check('body 显式映射：五机 slug/color 正确', () => {
  assert.equal(V.bodySlugOfVariant('1920s-black'), '1920s');
  assert.equal(V.bodySlugOfVariant('2020s-mint'), '2020s');
  assert.equal(V.bodyColorOfVariant('2020s-mint'), '#adc4b8');
  assert.equal(V.bodyColorOfVariant('1950s-cream'), '#c8b9a6');
});

if (failures.length > 0) {
  console.log('\nFAIL total=' + failures.length);
  process.exit(1);
}
console.log('\nPASS total=' + 10);
