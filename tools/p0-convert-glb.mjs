/**
 * 3D 查看器 P0 临时转换工具（不是正式资产管线）
 *
 * 背景：交付的 GLB（GLTFExporter 输出）被 ArkGraphics 3D 的 Scene.load 直接拒绝
 * （"Scene creation failed"），逐项剥离扩展/贴图/索引均未解决。本工具把每个网格节点
 * 的几何重打包为独立 bufferView/accessor（保留索引），并按节点复制网格；输出可被
 * Scene.load 接受。P0 只用它验证交互链，P1 前需由模型侧给出正式导出方案。
 *
 * 用法：node tools/p0-convert-glb.mjs <in.glb> <out.glb> [strip]
 *   strip：同时去掉材质上的 KHR_texture_transform（P0 探针用，正常不需要）
 */
import fs from 'fs';
const inPath = process.argv[2], outPath = process.argv[3], stripExt = process.argv[4] === 'strip';
const buf = fs.readFileSync(inPath);
const total = buf.readUInt32LE(8);
let off = 12, json = null, bin = null;
while (off < total) {
  const cl = buf.readUInt32LE(off), ct = buf.readUInt32LE(off + 4);
  const d = buf.subarray(off + 8, off + 8 + cl);
  if (ct === 0x4E4F534A) json = JSON.parse(d.toString('utf8'));
  else if (ct === 0x004E4942) bin = d;
  off += 8 + cl;
}
const compSize = { 5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4 };
const numComp = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT2: 4, MAT3: 9, MAT4: 16 };
function readAccessor(idx) {
  const acc = json.accessors[idx], bv = json.bufferViews[acc.bufferView];
  const cs = compSize[acc.componentType], nc = numComp[acc.type];
  const stride = bv.byteStride || cs * nc;
  const base = (bv.byteOffset || 0) + (acc.byteOffset || 0);
  const out = [];
  for (let i = 0; i < acc.count; i++) {
    const row = [];
    for (let c = 0; c < nc; c++) {
      const o = base + i * stride + c * cs;
      if (acc.componentType === 5126) row.push(bin.readFloatLE(o));
      else if (acc.componentType === 5123) row.push(bin.readUInt16LE(o));
      else if (acc.componentType === 5125) row.push(bin.readUInt32LE(o));
      else if (acc.componentType === 5121) row.push(bin.readUInt8(o));
      else if (acc.componentType === 5122) row.push(bin.readInt16LE(o));
    }
    out.push(row);
  }
  return out;
}
// expand instancing
const parents = [];
json.nodes.forEach((n, i) => { for (const c of (n.children || [])) parents.push({ p: i, c }); });
for (let ni = 0; ni < json.nodes.length; ni++) {
  const n = json.nodes[ni];
  if (!n.extensions || !n.extensions.EXT_mesh_gpu_instancing) continue;
  const at = n.extensions.EXT_mesh_gpu_instancing.attributes || {};
  if (at.TRANSLATION === undefined) continue;
  const tr = readAccessor(at.TRANSLATION);
  const ro = at.ROTATION !== undefined ? readAccessor(at.ROTATION) : null;
  const sc = at.SCALE !== undefined ? readAccessor(at.SCALE) : null;
  const newIdx = [];
  for (let i = 0; i < tr.length; i++) {
    const nn = { name: (n.name || 'inst') + '_i' + i, mesh: n.mesh, translation: tr[i] };
    if (ro) nn.rotation = ro[i];
    if (sc) nn.scale = sc[i];
    newIdx.push(json.nodes.length);
    json.nodes.push(nn);
  }
  for (const p of parents) {
    if (p.c === ni) { const arr = json.nodes[p.p].children; const pos = arr.indexOf(ni); if (pos >= 0) arr.splice(pos, 1, ...newIdx); }
  }
  for (const s of json.scenes) { const pos = (s.nodes || []).indexOf(ni); if (pos >= 0) s.nodes.splice(pos, 1, ...newIdx); }
  delete n.extensions.EXT_mesh_gpu_instancing;
  if (Object.keys(n.extensions).length === 0) delete n.extensions;
}
json.extensionsUsed = (json.extensionsUsed || []).filter(e => e !== 'EXT_mesh_gpu_instancing');
json.extensionsRequired = (json.extensionsRequired || []).filter(e => e !== 'EXT_mesh_gpu_instancing');
// walk all nodes
const keep = [];
const seen = new Set();
function walk(i) { if (seen.has(i)) return; seen.add(i); keep.push(i); for (const c of (json.nodes[i].children || [])) walk(c); }
for (const s of json.scenes) for (const r of (s.nodes || [])) walk(r);
const newNodes = [], newMeshes = [], newAcc = [], newBv = [], chunks = [];
let cursor = 0;
const map = {};
const matMap = {};
const newMats = [];
const usedTex = new Set(), usedImg = new Set(), usedSamp = new Set();
function addBv(data, target, stride) {
  const nb = { buffer: 0, byteOffset: cursor, byteLength: data.length };
  if (target !== undefined) nb.target = target;
  if (stride !== undefined) nb.byteStride = stride;
  newBv.push(nb); chunks.push(data); cursor += data.length;
  if (cursor % 4) { const p = 4 - (cursor % 4); chunks.push(Buffer.alloc(p)); cursor += p; }
  return newBv.length - 1;
}
function copyMaterial(mi) {
  if (matMap[mi] !== undefined) return matMap[mi];
  const m = JSON.parse(JSON.stringify(json.materials[mi]));
  if (stripExt) {
    const strip = (o) => { if (!o || typeof o !== 'object') return; for (const k of ['baseColorTexture', 'metallicRoughnessTexture', 'normalTexture', 'emissiveTexture', 'occlusionTexture']) if (o[k] && o[k].extensions) delete o[k].extensions; };
    strip(m);
  }
  const infos = [];
  if (m.pbrMetallicRoughness) { if (m.pbrMetallicRoughness.baseColorTexture) infos.push(m.pbrMetallicRoughness.baseColorTexture); if (m.pbrMetallicRoughness.metallicRoughnessTexture) infos.push(m.pbrMetallicRoughness.metallicRoughnessTexture); }
  for (const k of ['normalTexture', 'occlusionTexture', 'emissiveTexture']) if (m[k]) infos.push(m[k]);
  for (const ti of infos) {
    if (ti.index !== undefined) {
      usedTex.add(ti.index);
      const t = json.textures[ti.index];
      if (t.source !== undefined) usedImg.add(t.source);
      if (t.sampler !== undefined) usedSamp.add(t.sampler);
    }
  }
  matMap[mi] = newMats.length; newMats.push(m);
  return matMap[mi];
}
for (const oldIdx of keep) {
  const n = json.nodes[oldIdx];
  const nn = { name: n.name };
  if (n.matrix) nn.matrix = n.matrix;
  if (n.translation) nn.translation = n.translation;
  if (n.rotation) nn.rotation = n.rotation;
  if (n.scale) nn.scale = n.scale;
  if (n.mesh !== undefined) {
    const prim = json.meshes[n.mesh].primitives[0];
    const attrs = {};
    for (const [k, ai] of Object.entries(prim.attributes)) {
      const a = json.accessors[ai]; const bv = json.bufferViews[a.bufferView];
      const cs = compSize[a.componentType], nc = numComp[a.type];
      const stride = bv.byteStride || cs * nc; const len = stride * a.count;
      const start = (bv.byteOffset || 0) + (a.byteOffset || 0);
      const data = bin.subarray(start, start + len);
      const na = JSON.parse(JSON.stringify(a));
      na.bufferView = addBv(data, bv.target, bv.byteStride);
      delete na.byteOffset;
      newAcc.push(na);
      attrs[k] = newAcc.length - 1;
    }
    let idxAcc;
    if (prim.indices !== undefined) {
      const a = json.accessors[prim.indices]; const bv = json.bufferViews[a.bufferView];
      const cs = compSize[a.componentType], nc = numComp[a.type];
      const stride = bv.byteStride || cs * nc; const len = stride * a.count;
      const start = (bv.byteOffset || 0) + (a.byteOffset || 0);
      const data = bin.subarray(start, start + len);
      const na = JSON.parse(JSON.stringify(a));
      na.bufferView = addBv(data, bv.target, bv.byteStride);
      delete na.byteOffset;
      newAcc.push(na);
      idxAcc = newAcc.length - 1;
    }
    nn.mesh = newMeshes.length;
    const mat = prim.material !== undefined ? copyMaterial(prim.material) : undefined;
    const p = { attributes: attrs, mode: 4 };
    if (idxAcc !== undefined) p.indices = idxAcc;
    if (mat !== undefined) p.material = mat;
    newMeshes.push({ primitives: [p] });
  }
  map[oldIdx] = newNodes.length; newNodes.push(nn);
}
for (const oldIdx of keep) {
  const nn = newNodes[map[oldIdx]];
  if (json.nodes[oldIdx].children) nn.children = json.nodes[oldIdx].children.map(c => map[c]).filter(c => c !== undefined);
}
const root = { name: 'root', children: json.scenes[0].nodes.map(r => map[r]) };
newNodes.push(root);
const rootIdx = newNodes.length - 1;
// textures/images/samplers
const sampList = [...usedSamp].sort((a, b) => a - b);
const imgList = [...usedImg].sort((a, b) => a - b);
const texList = [...usedTex].sort((a, b) => a - b);
const newSamp = sampList.map(si => JSON.parse(JSON.stringify(json.samplers[si])));
const newImg = [];
for (const ii of imgList) {
  const im = json.images[ii];
  const bv = json.bufferViews[im.bufferView];
  const data = bin.subarray(bv.byteOffset || 0, (bv.byteOffset || 0) + bv.byteLength);
  const ni = { bufferView: addBv(data, undefined, undefined), mimeType: im.mimeType };
  newImg.push(ni);
}
const texMap = {};
const newTex = texList.map((ti, i) => {
  const t = JSON.parse(JSON.stringify(json.textures[ti]));
  if (t.sampler !== undefined) t.sampler = sampList.indexOf(t.sampler);
  if (t.source !== undefined) t.source = imgList.indexOf(t.source);
  texMap[ti] = i;
  return t;
});
for (const m of newMats) {
  const infos = [];
  if (m.pbrMetallicRoughness) { if (m.pbrMetallicRoughness.baseColorTexture) infos.push(m.pbrMetallicRoughness.baseColorTexture); if (m.pbrMetallicRoughness.metallicRoughnessTexture) infos.push(m.pbrMetallicRoughness.metallicRoughnessTexture); }
  for (const k of ['normalTexture', 'occlusionTexture', 'emissiveTexture']) if (m[k]) infos.push(m[k]);
  for (const ti of infos) if (ti.index !== undefined) ti.index = texMap[ti.index];
}
const newBin = Buffer.concat(chunks);
const out = {
  asset: json.asset, scene: 0, scenes: [{ nodes: [rootIdx] }], nodes: newNodes, meshes: newMeshes,
  materials: newMats, accessors: newAcc, bufferViews: newBv, buffers: [{ byteLength: newBin.length }],
};
if (newTex.length) out.textures = newTex;
if (newImg.length) out.images = newImg;
if (newSamp.length) out.samplers = newSamp;
if (json.extensionsUsed && json.extensionsUsed.length) out.extensionsUsed = json.extensionsUsed;
let s = JSON.stringify(out);
while (s.length % 4) s += ' ';
const jb = Buffer.from(s, 'utf8');
const pad = (4 - (newBin.length % 4)) % 4;
const bo = Buffer.concat([newBin, Buffer.alloc(pad)]);
const tl = 12 + 8 + jb.length + 8 + bo.length;
const head = Buffer.alloc(12); head.writeUInt32LE(0x46546C67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(tl, 8);
const jh = Buffer.alloc(8); jh.writeUInt32LE(jb.length, 0); jh.writeUInt32LE(0x4E4F534A, 4);
const bh = Buffer.alloc(8); bh.writeUInt32LE(bo.length, 0); bh.writeUInt32LE(0x004E4942, 4);
fs.writeFileSync(outPath, Buffer.concat([head, jh, jb, bh, bo]));
console.log('genhier-tex wrote', outPath, tl, 'nodes', newNodes.length, 'meshes', newMeshes.length, 'mats', newMats.length, 'tex', newTex.length, 'acc', newAcc.length, 'bv', newBv.length);
