// 回车 · 舞台槽位几何与标准件登记静态断言（2026-12-01 清理批）
// 本文件替代旧的旋钮静态断言（其引用的机件文件早已在早期批次删除，长期处于加载失败态）。
// 现在锁死三件事：① 顶盖槽位命名（Stage26／Index 同源）；② 纸区与顶盖槽位权重 320:138；
// ③ 标准件登记恰为 8 件。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.dirname(path.dirname(here));
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');

const stage = read('entry/src/main/ets/components/type26/Stage26.ets');
const index = read('entry/src/main/ets/pages/Index.ets');
const variants = read('entry/src/main/ets/model/PartVariants.ets');

test('舞台槽位：顶盖槽命名同源、纸区/顶盖权重 320:138、标准件登记 8 件', () => {
  assert.ok(stage.includes('topCoverH: number = 0;'), 'StageLayout 缺 topCoverH');
  assert.ok(stage.includes('@BuilderParam topCoverZone'), 'Stage26 缺 topCoverZone 槽位');
  assert.ok(stage.includes('W_PAPER_ONLY: number = 320;'), '纸区权重不是 320');
  assert.ok(stage.includes('W_TOPCOVER_ONLY: number = 138;'), '顶盖槽位权重不是 138');
  assert.ok(stage.includes('this.topCoverH = rest * W_TOPCOVER_ONLY / W_REST_SUM;'),
    '顶盖槽位高未按权重派生');
  assert.ok(index.includes('stageTopCover()'), 'Index 缺 stageTopCover');
  assert.ok(index.includes('topCoverZone: (): void => { this.stageTopCover() }'), 'Index 未接顶盖槽位');
  assert.ok(index.includes(".id('p26_top_cover')"), '顶盖槽位 dump id 不是 p26_top_cover');
  const parts = variants.match(/^\s*part: '/gm) || [];
  assert.equal(parts.length, 8, '标准件登记应恰为 8 件');
});