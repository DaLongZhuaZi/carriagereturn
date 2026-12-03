/**
 * 1920s Upright Typewriter — Procedural Three.js Model (Pass 4/5: Material & Lighting)
 * Coordinate frame: Y-up, right-handed, front facing +Z, resting on Y = 0.
 * Unit: 1 unit = 1 meter.
 * Observed-surface PBR and a procedural alignment-scale decal.
 */

export const PART_DEFINITIONS = [
  { id: 'body_frame', label: '机身铸铁框架 (Body Frame)', explodeDir: [0, -0.02, 0.01] },
  { id: 'top_cover', label: '顶盖与双色带盒 (Top Cover)', explodeDir: [0, 0.08, 0.02] },
  { id: 'typebar_basket', label: '字臂组', explodeDir: [0, 0.03, 0.07] },
  { id: 'carriage_platen', label: '纸卷滚筒与托架 (Carriage & Platen)', explodeDir: [0, 0.06, -0.08] },
  { id: 'keyboard', label: '圆键键盘与空格键', explodeDir: [0, -0.01, 0.09] },
  { id: 'paper_sheet', label: '打印纸张 (Paper Sheet)', explodeDir: [0, 0.11, -0.06] }
];

function createAlignmentScale(THREE) {
  const canvas = document.createElement('canvas');
  canvas.width = 512; canvas.height = 128;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#202125';
  ctx.fillRect(0, 0, 512, 128);
  ctx.fillStyle = '#e5dccb';
  for (let i = 0; i < 40; i++) {
    const major = i % 5 === 0;
    ctx.fillRect(12 + i * 12.2, major ? 18 : 42, major ? 3 : 2, major ? 80 : 52);
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

// Normalize UV density by world scale (meters -> tile factor) so ExtrudeGeometry and BoxGeometry share identical crinkle scale!
function normalizeMetricUVs(geo, scalePerMeter = 12.0) {
  const pos = geo.attributes.position;
  const norm = geo.attributes.normal;
  const uv = geo.attributes.uv;
  if (!pos || !norm || !uv) return geo;
  for (let i = 0; i < pos.count; i++) {
    const nx = Math.abs(norm.getX(i));
    const ny = Math.abs(norm.getY(i));
    const nz = Math.abs(norm.getZ(i));
    const x = pos.getX(i);
    const y = pos.getY(i);
    const z = pos.getZ(i);
    if (nx >= ny && nx >= nz) uv.setXY(i, z * scalePerMeter, y * scalePerMeter);
    else if (ny >= nx && ny >= nz) uv.setXY(i, x * scalePerMeter, z * scalePerMeter);
    else uv.setXY(i, x * scalePerMeter, y * scalePerMeter);
  }
  uv.needsUpdate = true;
  return geo;
}

function roundedRectShape(THREE, w, h, r) {
  const s = new THREE.Shape();
  const hw = w / 2;
  const hh = h / 2;
  const rr = Math.min(r, hw, hh);
  s.moveTo(-hw + rr, -hh);
  s.lineTo(hw - rr, -hh);
  s.quadraticCurveTo(hw, -hh, hw, -hh + rr);
  s.lineTo(hw, hh - rr);
  s.quadraticCurveTo(hw, hh, hw - rr, hh);
  s.lineTo(-hw + rr, hh);
  s.quadraticCurveTo(-hw, hh, -hw, hh - rr);
  s.lineTo(-hw, -hh + rr);
  s.quadraticCurveTo(-hw, -hh, -hw + rr, -hh);
  return s;
}

// Exterior finishes use dielectric or metallic BRDFs. Small repeating
// patterns are restricted to the actual fibrous and turned working surfaces.
function applyObservedFinishes(THREE, root, year) {
  const enclosureRoughness = {
    1920: [.36, .235], 1930: [.26, .235], 1950: [.355, .218],
    1960: [.38, .343], 2020: [.345, .306],
  }[year];
  const textures = new Map();
  const materials = new Map();
  const band = value => Math.round(Math.max(0, Math.min(255, value)));
  function makeMap(kind) {
    if (textures.has(kind)) return textures.get(kind);
    const width = kind === 'paper' ? 512 : 256;
    const height = kind === 'paper' ? 512 : 128;
    const data = new Uint8Array(width * height * 4);
    let seed = year + 661;
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        const noise = (seed >>> 24) / 255 - .5;
        const i = (y * width + x) * 4;
        if (kind === 'paper') {
          const fiber = Math.sin(.96 * x + .074 * y + .43 * Math.sin(y / 21));
          const variation = Math.sin(x / 37 + y / 49) * .55;
          const color = band(252 + 2.5 * noise + .75 * fiber + variation);
          data[i] = data[i + 1] = data[i + 2] = color;
        } else {
          const warp = Math.cos(x * Math.PI / 6);
          const weft = Math.cos(y * Math.PI / 5);
          const turn = Math.sin(y * Math.PI / 7 + .15 * Math.sin(x / 23));
          data[i] = data[i + 2] = 255;
          data[i + 1] = band(kind === 'ribbon'
            ? 244 + 4 * warp * weft + 2 * noise
            : 244 + 4 * turn + 2 * noise);
        }
        data[i + 3] = 255;
      }
    }
    const texture = new THREE.DataTexture(data, width, height);
    texture.name = {
      paper: 'Uncoated typing paper • fiber tint',
      rubber: 'Turned rubber sleeve • sheen variation',
      ribbon: 'Woven ink ribbon • sheen variation',
    }[kind];
    texture.colorSpace = kind === 'paper' ? THREE.SRGBColorSpace : THREE.NoColorSpace;
    texture.magFilter = THREE.LinearFilter;
    texture.minFilter = THREE.LinearMipmapLinearFilter;
    texture.generateMipmaps = true;
    texture.needsUpdate = true;
    textures.set(kind, texture);
    return texture;
  }
  function wrinkleEnamelMaps() {
    const size = 512;
    const gridSize = 79;
    const grid = new Float32Array(gridSize * gridSize);
    let seed = 192405;
    for (let i = 0; i < grid.length; i++) {
      seed = (Math.imul(1664525, seed) + 1013904223) >>> 0;
      grid[i] = (seed >>> 9) / 8388607;
    }
    function sample(u, v) {
      const x = u * gridSize;
      const y = v * gridSize;
      const ix = Math.floor(x), iy = Math.floor(y);
      const weight = t => t * t * (3 - 2 * t);
      const dx = weight(x - ix), dy = weight(y - iy);
      const lightAt = (cx, cy) => grid[((cy + gridSize) % gridSize) * gridSize + (cx + gridSize) % gridSize];
      const lower = THREE.MathUtils.lerp(lightAt(ix, iy), lightAt(ix + 1, iy), dx);
      const upper = THREE.MathUtils.lerp(lightAt(ix, iy + 1), lightAt(ix + 1, iy + 1), dx);
      return THREE.MathUtils.lerp(lower, upper, dy);
    }
    const relief = new Float32Array(size * size);
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const u = x / size, v = y / size;
        const grain = sample(u, v);
        const ridge = 1 - Math.abs(grain * 2 - 1);
        relief[y * size + x] = .81 * ridge ** 2.45 + .19 * sample(v, u);
      }
    }
    const normal = new Uint8Array(size * size * 4);
    const packed = new Uint8Array(size * size * 4);
    const at = (x, y) => relief[((y + size) % size) * size + (x + size) % size];
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const gx = .55 * (at(x - 1, y) - at(x + 1, y));
        const gy = .55 * (at(x, y - 1) - at(x, y + 1));
        const length = Math.hypot(gx, gy, 1);
        const i = (y * size + x) * 4;
        normal[i] = band(127.5 + 127.5 * gx / length);
        normal[i + 1] = band(127.5 + 127.5 * gy / length);
        normal[i + 2] = band(127.5 + 127.5 / length);
        normal[i + 3] = 255;
        packed[i] = packed[i + 2] = packed[i + 3] = 255;
        packed[i + 1] = band(118 - 30 * at(x, y));
      }
    }
    function texture(bytes, name) {
      const result = new THREE.DataTexture(bytes, size, size);
      result.name = name;
      result.wrapS = result.wrapT = THREE.RepeatWrapping;
      result.magFilter = THREE.LinearFilter;
      result.minFilter = THREE.LinearMipmapLinearFilter;
      result.generateMipmaps = true;
      result.needsUpdate = true;
      return result;
    }
    return { normal: texture(normal, 'Cast frame • wrinkle lacquer relief'),
      packed: texture(packed, 'Cast frame • wrinkle lacquer roughness') };
  }
  const wrinkle = year === 1920 ? wrinkleEnamelMaps() : null;
  root.traverse(mesh => {
    if (!mesh.isMesh || Array.isArray(mesh.material)) return;
    const original = mesh.material;
    const name = original.name.toLowerCase();
    const declared = original.userData.finish;
    const surface = mesh.name.toLowerCase();
    const isRoller = /^(roller|(?:carriage_)?platen[_ ](?:roller|rubber|body))/.test(surface)
      && /rubber/.test(name);
    const isDeck = /^(upper_crown|cover_shoulders|top_shoulder|top_spool_cover)/.test(surface);
    let finish = '';
    if (/paper/.test(name)) finish = 'paper';
    else if (/ribbon/.test(name)) finish = 'ribbon';
    else if (isRoller) finish = 'rubber';
    else if (/chrome|burnished/.test(name)) finish = 'polished';
    else if (/satin.*steel|end plate/.test(name)) finish = 'satin';
    else if (/lacquer|upper enamel|molded skirt|enamel|apron|fascia/.test(name) ||
      declared === 'paint' || declared === 'coat') finish = isDeck || declared === 'coat' ? 'deck' : 'case';
    if (!finish) return;
    // The 1920s scale retains the functional graduation decal.
    const key = original.uuid + '/' + finish;
    if (materials.has(key)) {
      mesh.material = materials.get(key);
      return;
    }
    const material = original.clone();
    material.name = original.name + (finish === 'deck' ? ' — upper coat' : '');
    if (finish === 'case' || finish === 'deck') {
      // Nickel or steel under an intact coat is optically dielectric.
      material.metalness = 0;
      material.roughness = enclosureRoughness[finish === 'deck' ? 1 : 0];
      if (finish === 'case' && declared === 'paint' && wrinkle) {
        material.roughness = 1;
        material.normalMap = wrinkle.normal;
        // Exported glTF uses its derivative-tangent Y convention.
        material.normalScale.set(.28, -.28);
        material.roughnessMap = material.metalnessMap = wrinkle.packed;
      }
    } else if (finish === 'polished') {
      material.metalness = .97;
      material.roughness = year === 1920 ? .218 : year === 2020 ? .161 : .153;
    } else if (finish === 'satin') {
      material.metalness = .87;
      material.roughness = .30;
    } else if (finish === 'paper') {
      material.map = original.map ?? makeMap('paper');
      material.roughness = .91;
    } else if (finish === 'ribbon' || finish === 'rubber') {
      material.roughness = finish === 'ribbon' ? .89 : .69;
      material.roughnessMap = material.metalnessMap = makeMap(finish);
    }
    materials.set(key, material);
    mesh.material = material;
  });
}


export function createTypewriter1920sModel(THREE, options = {}) {
  const root = new THREE.Group();
  root.name = 'typewriter_1920s_upright';


  const castIronMat = new THREE.MeshStandardMaterial({
    name: 'Black crinkle enamel',
    userData: { finish: 'paint' },
    color: 0x202022,
    roughness: 0.46,
    metalness: 0.24
  });
  const glossBlackMat = new THREE.MeshStandardMaterial({
    name: 'Gloss black enamel',
    userData: { finish: 'coat' },
    color: 0x111215,
    roughness: 0.18,
    metalness: 0.15
  });
  const cavityDarkMat = new THREE.MeshStandardMaterial({
    name: 'Dark recessed iron',
    userData: { finish: 'cavity' },
    color: 0x0c0d0f,
    roughness: 0.85,
    metalness: 0.10
  });
  const chromeMat = new THREE.MeshStandardMaterial({
    name: 'Polished chrome',
    userData: { finish: 'chrome' },
    color: 0xd3d3d0,
    roughness: 0.217,
    metalness: 0.92
  });
  const segMat = new THREE.MeshStandardMaterial({
    name: 'Satin typebar steel',
    userData: { finish: 'steel' },
    color: 0x7e7a72,
    roughness: 0.23,
    metalness: 0.88
  });
  const brassMat = new THREE.MeshStandardMaterial({
    name: 'Brushed warm brass',
    userData: { finish: 'brass' },
    color: 0xd5a54b,
    roughness: 0.29,
    metalness: 0.88
  });
  const ivoryMat = new THREE.MeshStandardMaterial({
    name: 'Ivory cap polymer',
    userData: { finish: 'keys' },
    color: 0xe7d5a6,
    roughness: 0.29,
    metalness: 0.0
  });
  const rubberMat = new THREE.MeshStandardMaterial({
    name: 'Black platen rubber',
    userData: { finish: 'rubber' },
    color: 0x191a1c,
    roughness: 0.8,
    metalness: 0.0
  });
  const ribbonMat = new THREE.MeshStandardMaterial({
    name: 'Ink ribbon fabric',
    userData: { finish: 'ribbon' },
    color: 0x212123,
    roughness: 0.9,
    metalness: 0.0,
    side: THREE.DoubleSide
  });
  const scaleMat = new THREE.MeshStandardMaterial({
    name: 'Alignment scale',
    userData: { finish: 'scale' },
    color: 0xffffff,
    map: createAlignmentScale(THREE),
    roughness: 0.38,
    metalness: 0.15
  });
  const paperMat = new THREE.MeshStandardMaterial({
    name: 'Warm typing paper',
    userData: { finish: 'paper' },
    color: 0xe9dbbc,
    roughness: 0.86,
    metalness: 0.0,
    side: THREE.DoubleSide
  });

  function inkTexture(width, height, draw) {
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    draw(canvas.getContext('2d'), width, height);
    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    return texture;
  }

  const parts = {};
  for (const def of PART_DEFINITIONS) {
    const g = new THREE.Group();
    g.name = def.id;
    g.userData.partId = def.id;
    g.userData.label = def.label;
    g.userData.basePosition = [0, 0, 0];
    g.userData.explodeDir = def.explodeDir;
    root.add(g);
    parts[def.id] = g;
  }

  function addMesh(parent, name, geo, mat, pos = [0, 0, 0], rot = [0, 0, 0], normalizeUV = false) {
    if (normalizeUV) normalizeMetricUVs(geo, 12.0);
    const m = new THREE.Mesh(geo, mat);
    m.name = name;
    m.position.set(pos[0], pos[1], pos[2]);
    m.rotation.set(rot[0], rot[1], rot[2]);
    m.castShadow = true;
    m.receiveShadow = true;
    m.userData.explodeWithParent = true;
    parent.add(m);
    return m;
  }

  function addSlottedScrew(parent, name, pos, rot = [0, 0, 0], radius = 0.0040) {
    const g = new THREE.Group();
    g.name = name;
    g.position.set(...pos);
    g.rotation.set(...rot);
    g.userData.explodeWithParent = true;
    const shape = new THREE.Shape();
    shape.absarc(0, 0, radius, 0, Math.PI * 2);
    const groove = new THREE.Path();
    const length = radius * .68;
    const width = radius * .13;
    groove.moveTo(-length, -width);
    groove.lineTo(-length, width);
    groove.lineTo(length, width);
    groove.lineTo(length, -width);
    groove.closePath();
    shape.holes.push(groove);
    const facing = new THREE.ExtrudeGeometry(shape, {
      depth: radius * .29, bevelEnabled: true, bevelThickness: radius * .072,
      bevelSize: radius * .060, bevelSegments: 2, curveSegments: 10,
    });
    addMesh(g, name + '_machined_head', facing, chromeMat, [0, 0, 0], [0, 0, .42]);
    addMesh(g, name + '_recess', new THREE.CircleGeometry(radius * .92, 16), cavityDarkMat, [0, 0, -.00040]);
    parent.add(g);
    return g;
  }

  // =========================================================================
  // 1. BODY FRAME (body_frame)
  // =========================================================================
  const body = parts.body_frame;

  const uShape = new THREE.Shape();
  uShape.moveTo(-0.160, 0.062);
  uShape.lineTo(0.160, 0.062);
  uShape.lineTo(0.160, 0.175);
  uShape.lineTo(0.098, 0.175);
  uShape.bezierCurveTo(0.092, 0.104, 0.056, 0.094, 0.0, 0.094);
  uShape.bezierCurveTo(-0.056, 0.094, -0.092, 0.104, -0.098, 0.175);
  uShape.lineTo(-0.160, 0.175);
  uShape.closePath();

  const frontUgeo = new THREE.ExtrudeGeometry(uShape, {
    depth: 0.018, bevelEnabled: true, bevelThickness: 0.003, bevelSize: 0.0025, bevelSegments: 3, curveSegments: 32
  });
  addMesh(body, 'body_front_u_facade', frontUgeo, castIronMat, [0, 0, 0.012], [0, 0, 0], true);

  const sideWallShape = new THREE.Shape();
  sideWallShape.moveTo(-0.145, 0.008);
  sideWallShape.lineTo(0.164, 0.008);
  sideWallShape.quadraticCurveTo(0.176, 0.008, 0.176, 0.018);
  sideWallShape.lineTo(0.176, 0.025);
  sideWallShape.quadraticCurveTo(0.176, 0.035, 0.158, 0.038);
  sideWallShape.lineTo(0.044, 0.058);
  sideWallShape.quadraticCurveTo(0.032, 0.062, 0.032, 0.080);
  sideWallShape.lineTo(0.032, 0.173);
  sideWallShape.quadraticCurveTo(0.032, 0.180, 0.018, 0.180);
  sideWallShape.lineTo(-0.145, 0.180);
  sideWallShape.closePath();

  const sideWallGeo = new THREE.ExtrudeGeometry(sideWallShape, {
    depth: 0.020, bevelEnabled: true, bevelThickness: 0.0025, bevelSize: 0.002, bevelSegments: 3, curveSegments: 18
  });
  sideWallGeo.rotateY(-Math.PI / 2);
  addMesh(body, 'body_side_wall_left', sideWallGeo, castIronMat, [-0.140, 0, 0], [0, 0, 0], true);
  addMesh(body, 'body_side_wall_right', sideWallGeo.clone(), castIronMat, [0.160, 0, 0], [0, 0, 0], true);

  addMesh(body, 'body_cavity_back_wall', new THREE.BoxGeometry(0.286, 0.166, 0.016), cavityDarkMat, [0, 0.095, -0.074]);
  addMesh(body, 'body_keyboard_inner_apron', new THREE.BoxGeometry(0.286, 0.056, 0.014), cavityDarkMat, [0, 0.040, 0.014]);
  addMesh(body, 'body_keyboard_cavity_floor', new THREE.BoxGeometry(0.292, 0.014, 0.182), cavityDarkMat, [0, 0.014, 0.082], [0.10, 0, 0]);

  const barShape = roundedRectShape(THREE, 0.322, 0.015, 0.0065);
  const barExtrude = new THREE.ExtrudeGeometry(barShape, {
    depth: 0.013, bevelEnabled: true, bevelThickness: 0.0026, bevelSize: 0.0022, bevelSegments: 3, curveSegments: 14
  });
  barExtrude.rotateX(Math.PI / 2);
  addMesh(body, 'body_front_crossbar', barExtrude, castIronMat, [0, 0.021, 0.168], [0, 0, 0], true);

  const plateShape = roundedRectShape(THREE, 0.056, 0.0110, 0.0025);
  const plateGeo = new THREE.ExtrudeGeometry(plateShape, {
    depth: 0.0026, bevelEnabled: true, bevelThickness: 0.0008, bevelSize: 0.0008, bevelSegments: 2
  });
  normalizeMetricUVs(plateGeo, 18.0);
  addMesh(body, 'body_brass_nameplate', plateGeo, brassMat, [0, 0.0145, 0.1775]);
  const plateInsert = new THREE.MeshStandardMaterial({
    name: 'Engraved brass nameplate face', map: inkTexture(512, 128, (ctx, w, h) => {
      ctx.fillStyle = '#ab854a'; ctx.fillRect(0, 0, w, h);
      ctx.strokeStyle = '#dbb16a'; ctx.lineWidth = 3; ctx.strokeRect(8, 8, w - 16, h - 16);
      ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
      ctx.fillStyle = '#342819'; ctx.font = 'bold 32px Georgia';
      ctx.fillText('UNDERWOOD', w / 2, 49);
      ctx.font = '18px Georgia'; ctx.fillText('STANDARD No. 5', w / 2, 90);
    }), metalness: .62, roughness: .33,
  });
  addMesh(body, 'body_nameplate_inscription', new THREE.PlaneGeometry(.043, .0087), plateInsert, [0, .0145, .18105]);
  for (const sx of [-1, 1]) {
    addMesh(body, sx < 0 ? 'body_nameplate_rivet_l' : 'body_nameplate_rivet_r', new THREE.SphereGeometry(0.0014, 10, 8), brassMat, [sx * 0.0235, 0.0145, 0.181]);
  }

  addSlottedScrew(body, 'body_screw_front_l', [-0.130, 0.145, 0.033], [0, 0, 0], 0.0040);
  addSlottedScrew(body, 'body_screw_front_r', [0.130, 0.145, 0.033], [0, 0, 0], 0.0040);
  addSlottedScrew(body, 'body_screw_apron_r', [0.141, 0.072, 0.033], [0, 0, 0], 0.0036);

  for (const sx of [-1, 1]) {
    addMesh(body, sx < 0 ? 'body_carriage_mount_l' : 'body_carriage_mount_r', new THREE.BoxGeometry(0.028, 0.018, 0.042), castIronMat, [sx * 0.130, 0.184, -0.115], [0, 0, 0], true);
  }

  addMesh(body, 'body_rear_backplate_inferred', new THREE.BoxGeometry(0.308, 0.168, 0.018), castIronMat, [0, 0.094, -0.138], [0, 0, 0], true);
  addMesh(body, 'body_rear_hatch_inferred', new THREE.BoxGeometry(0.206, 0.095, 0.008), castIronMat, [0, 0.088, -0.148], [0, 0, 0], true);
  for (const [sx, sy] of [[-1, 1], [1, 1], [-1, -1], [1, -1]]) {
    addSlottedScrew(body, `body_rear_screw_${sx}_${sy}`, [sx * 0.090, 0.088 + sy * 0.036, -0.152], [0, Math.PI, 0], 0.0036);
  }
  addMesh(body, 'body_bottom_frame_inferred', new THREE.BoxGeometry(0.308, 0.008, 0.298), cavityDarkMat, [0, 0.009, 0.008]);
  const footGeo = new THREE.CylinderGeometry(0.014, 0.016, 0.008, 16);
  for (const [fx, fz, tag] of [[-0.136, 0.145, 'fl'], [0.136, 0.145, 'fr'], [-0.134, -0.125, 'rl'], [0.134, -0.125, 'rr']]) {
    addMesh(body, `body_foot_${tag}_inferred`, footGeo, rubberMat, [fx, 0.004, fz]);
  }

  // =========================================================================
  // 2. TOP COVER (top_cover)
  // =========================================================================
  const top = parts.top_cover;

  for (const sx of [-1, 1]) {
    const tag = sx < 0 ? 'left' : 'right';
    const shShape = new THREE.Shape();
    shShape.moveTo(0.092, -0.056);
    shShape.lineTo(0.168, -0.056);
    shShape.quadraticCurveTo(0.172, -0.056, 0.172, -0.048);
    shShape.lineTo(0.172, 0.036);
    shShape.quadraticCurveTo(0.172, 0.044, 0.162, 0.044);
    shShape.lineTo(0.094, 0.044);
    shShape.quadraticCurveTo(0.088, 0.036, 0.088, 0.010);
    shShape.quadraticCurveTo(0.088, -0.035, 0.092, -0.056);
    if (sx < 0) {
      const mPts = shShape.getPoints(24).map((p) => new THREE.Vector2(-p.x, p.y)).reverse();
      const mShape = new THREE.Shape(mPts);
      const geo = new THREE.ExtrudeGeometry(mShape, {
        depth: 0.009, bevelEnabled: true, bevelThickness: 0.002, bevelSize: 0.002, bevelSegments: 3
      });
      geo.rotateX(Math.PI / 2);
      addMesh(top, `top_shoulder_${tag}`, geo, glossBlackMat, [0, 0.186, -0.006]);
    } else {
      const geo = new THREE.ExtrudeGeometry(shShape, {
        depth: 0.009, bevelEnabled: true, bevelThickness: 0.002, bevelSize: 0.002, bevelSegments: 3
      });
      geo.rotateX(Math.PI / 2);
      addMesh(top, `top_shoulder_${tag}`, geo, glossBlackMat, [0, 0.186, -0.006]);
    }
  }
  addMesh(top, 'top_rear_bridge', new THREE.BoxGeometry(0.200, 0.010, 0.018), glossBlackMat, [0, 0.181, -0.056]);

  addSlottedScrew(top, 'top_deck_screw_l', [-0.158, 0.1885, 0.030], [-Math.PI / 2, 0, 0], 0.0028);
  addSlottedScrew(top, 'top_deck_screw_r', [0.158, 0.1885, 0.030], [-Math.PI / 2, 0, 0], 0.0028);

  const spoolPoints = [
    new THREE.Vector2(0.000, 0.000),
    new THREE.Vector2(0.0355, 0.000),
    new THREE.Vector2(0.0355, 0.0035),
    new THREE.Vector2(0.0335, 0.0045),
    new THREE.Vector2(0.0335, 0.0215),
    new THREE.Vector2(0.0305, 0.0238),
    new THREE.Vector2(0.0270, 0.0238),
    new THREE.Vector2(0.0260, 0.0225),
    new THREE.Vector2(0.0045, 0.0225),
    new THREE.Vector2(0.0045, 0.0245),
    new THREE.Vector2(0.000, 0.0245)
  ];
  const spoolGeo = new THREE.LatheGeometry(spoolPoints, 32);
  for (const sx of [-1, 1]) {
    addMesh(top, sx < 0 ? 'top_spool_cover_left' : 'top_spool_cover_right', spoolGeo, glossBlackMat, [sx * 0.118, 0.188, -0.002]);
    const flange = new THREE.CylinderGeometry(.0127, .0127, .0018, 24);
    addMesh(top, 'spool_axis_flange_' + sx, flange, glossBlackMat, [sx * .118, .212, -.002]);
    addMesh(top, 'spool_axis_pin_' + sx, new THREE.CylinderGeometry(.0018, .0018, .007, 14), chromeMat,
      [sx * .118, .2147, -.002]);
    for (const offset of [-.0065, .0065]) {
      addMesh(top, 'spool_balance_rivet_' + sx + '_' + offset, new THREE.SphereGeometry(.0011, 8, 6),
        chromeMat, [sx * .118 + offset, .21285, -.002]);
    }
    addMesh(top, sx < 0 ? 'top_spool_nut_left' : 'top_spool_nut_right', new THREE.CylinderGeometry(0.0042, 0.0042, 0.0035, 16), chromeMat, [sx * 0.118, 0.213, -0.002]);
  }

  addMesh(top, 'top_vibrator_plate', new THREE.BoxGeometry(0.042, 0.028, 0.005), chromeMat, [0, 0.194, -0.052]);
  addMesh(top, 'top_vibrator_fork', new THREE.BoxGeometry(0.016, 0.034, 0.005), chromeMat, [0, 0.205, -0.060]);
  addSlottedScrew(top, 'top_vibrator_screw_l', [-0.012, 0.194, -0.049], [0, 0, 0], 0.0024);
  addSlottedScrew(top, 'top_vibrator_screw_r', [0.012, 0.194, -0.049], [0, 0, 0], 0.0024);

  for (const sx of [-1, 1]) {
    const tag = sx < 0 ? 'left' : 'right';
    addMesh(top, `top_guide_arm_${tag}`, new THREE.BoxGeometry(0.005, 0.022, 0.010), glossBlackMat, [sx * 0.024, 0.212, -0.058], [0, 0, sx * 0.35]);
    addMesh(top, `top_guide_brace_${tag}`, new THREE.BoxGeometry(0.005, 0.022, 0.010), glossBlackMat, [sx * 0.031, 0.212, -0.058], [0, 0, -sx * 0.30]);
  }

  const ribbonCurve = new THREE.CatmullRomCurve3([
    new THREE.Vector3(-0.090, 0.201, -0.010),
    new THREE.Vector3(-0.070, 0.204, -0.036),
    new THREE.Vector3(-0.028, 0.208, -0.056),
    new THREE.Vector3(0.0, 0.209, -0.061),
    new THREE.Vector3(0.028, 0.208, -0.056),
    new THREE.Vector3(0.070, 0.204, -0.036),
    new THREE.Vector3(0.090, 0.201, -0.010)
  ]);
  const rPts = ribbonCurve.getPoints(48);
  const rPos = [];
  const rIdx = [];
  const rUv = [];
  const halfH = 0.0065;
  for (let i = 0; i < rPts.length; i++) {
    const p = rPts[i];
    rPos.push(p.x, p.y - halfH, p.z);
    rPos.push(p.x, p.y + halfH, p.z);
    const u = i / (rPts.length - 1);
    rUv.push(u, 0, u, 1);
    if (i < rPts.length - 1) {
      const a = i * 2, b = a + 1, c = a + 2, d = a + 3;
      rIdx.push(a, c, b, b, c, d);
    }
  }
  const ribbonGeo = new THREE.BufferGeometry();
  ribbonGeo.setAttribute('position', new THREE.Float32BufferAttribute(rPos, 3));
  ribbonGeo.setAttribute('uv', new THREE.Float32BufferAttribute(rUv, 2));
  ribbonGeo.setIndex(rIdx);
  ribbonGeo.computeVertexNormals();
  addMesh(top, 'top_ink_ribbon', ribbonGeo, ribbonMat);

  // Alignment scale bars with graduated white tick texture
  addMesh(top, 'top_alignment_scale_l', new THREE.BoxGeometry(0.056, 0.004, 0.008), scaleMat, [-0.054, 0.189, -0.056]);
  addMesh(top, 'top_alignment_scale_r', new THREE.BoxGeometry(0.056, 0.004, 0.008), scaleMat, [0.054, 0.189, -0.056]);

  // Brass ribbon selector & bezel inspired by topcover-1920s.jpg
  addMesh(top, 'top_brass_selector_bezel', new THREE.BoxGeometry(0.015, 0.004, 0.024), brassMat, [-0.155, 0.189, -0.042]);
  addMesh(top, 'top_brass_selector_slot', new THREE.BoxGeometry(0.007, 0.005, 0.016), cavityDarkMat, [-0.155, 0.1895, -0.042]);
  addMesh(top, 'top_brass_selector_lever', new THREE.BoxGeometry(0.006, 0.008, 0.007), brassMat, [-0.155, 0.193, -0.038]);
  addMesh(top, 'top_brass_window_bezel', new THREE.BoxGeometry(0.024, 0.004, 0.015), brassMat, [0.152, 0.189, -0.042]);
  addMesh(top, 'top_brass_window_inset', new THREE.BoxGeometry(0.018, 0.005, 0.009), cavityDarkMat, [0.152, 0.1895, -0.042]);

  // =========================================================================
  // 3. TYPEBAR BASKET (typebar_basket)
  // =========================================================================
  const basket = parts.typebar_basket;
  const basketPivot = new THREE.Group();
  basketPivot.name = 'typebar_basket_tilted_assembly';
  basketPivot.position.set(0, 0.178, -0.042);
  basketPivot.rotation.x = 0.86;
  basket.add(basketPivot);

  const segRingShape = new THREE.Shape();
  const rIn = 0.022;
  const rOut = 0.056;
  const aStart = -Math.PI * 0.48;
  const aEnd = Math.PI * 0.48;
  segRingShape.moveTo(Math.sin(aStart) * rIn, Math.cos(aStart) * rIn);
  for (let i = 0; i <= 24; i++) {
    const a = aStart + (i / 24) * (aEnd - aStart);
    segRingShape.lineTo(Math.sin(a) * rOut, Math.cos(a) * rOut);
  }
  for (let i = 24; i >= 0; i--) {
    const a = aStart + (i / 24) * (aEnd - aStart);
    segRingShape.lineTo(Math.sin(a) * rIn, Math.cos(a) * rIn);
  }
  segRingShape.closePath();
  const segRingGeo = new THREE.ExtrudeGeometry(segRingShape, { depth: 0.007, bevelEnabled: true, bevelThickness: 0.001, bevelSize: 0.001, bevelSegments: 2 });
  segRingGeo.rotateX(Math.PI / 2);
  addMesh(basketPivot, 'basket_chrome_segment', segRingGeo, segMat, [0, 0.002, 0]);

  addMesh(basketPivot, 'basket_inner_core', new THREE.CylinderGeometry(0.022, 0.022, 0.007, 24, 1, false, -Math.PI * 0.48, Math.PI * 0.96), cavityDarkMat, [0, -0.003, 0]);

  addMesh(basketPivot, 'basket_center_clamp', new THREE.CylinderGeometry(0.017, 0.017, 0.004, 20, 1, false, -Math.PI * 0.45, Math.PI * 0.90), segMat, [0, 0.005, 0.006]);
  addSlottedScrew(basketPivot, 'basket_clamp_screw_l', [-0.008, 0.007, 0.012], [-Math.PI / 2, 0, 0], 0.0020);
  addSlottedScrew(basketPivot, 'basket_clamp_screw_r', [0.008, 0.007, 0.012], [-Math.PI / 2, 0, 0], 0.0020);

  const restArcGeo = new THREE.TorusGeometry(0.074, 0.0042, 10, 36, Math.PI * 0.92);
  addMesh(basketPivot, 'basket_rest_cushion', restArcGeo, rubberMat, [0, -0.004, 0], [Math.PI / 2, 0, 0.04]);

  // 40 radial brushed-chrome typebars + dark radial slot dividers + raised slugs
  const barCount = 40;
  const barGeo = new THREE.BoxGeometry(0.0018, 0.0026, 0.048);
  const barInst = new THREE.InstancedMesh(barGeo, chromeMat, barCount);
  barInst.name = 'basket_radial_typebars';
  barInst.castShadow = true;
  barInst.receiveShadow = true;
  barInst.userData.explodeWithParent = true;

  const slotGeo = new THREE.BoxGeometry(0.0009, 0.0018, 0.028);
  const slotInst = new THREE.InstancedMesh(slotGeo, cavityDarkMat, barCount - 1);
  slotInst.name = 'basket_radial_slots';
  slotInst.userData.explodeWithParent = true;

  const slugGeo = new THREE.BoxGeometry(0.0026, 0.0052, 0.0042);
  const slugInst = new THREE.InstancedMesh(slugGeo, chromeMat, barCount);
  slugInst.name = 'basket_type_slugs';
  slugInst.castShadow = true;
  slugInst.receiveShadow = true;
  slugInst.userData.explodeWithParent = true;

  const dummy = new THREE.Object3D();
  for (let i = 0; i < barCount; i++) {
    const t = i / (barCount - 1);
    const angle = (t - 0.5) * Math.PI * 0.90;
    const rx = Math.sin(angle);
    const rz = Math.cos(angle);
    const rMid = 0.054;
    dummy.position.set(rx * rMid, 0.003, rz * rMid);
    dummy.rotation.set(-0.08, angle, 0);
    dummy.updateMatrix();
    barInst.setMatrixAt(i, dummy.matrix);

    const rTip = 0.077;
    dummy.position.set(rx * rTip, 0.006, rz * rTip);
    dummy.rotation.set(-0.20, angle, 0);
    dummy.updateMatrix();
    slugInst.setMatrixAt(i, dummy.matrix);

    if (i < barCount - 1) {
      const aSlot = ((i + 0.5) / (barCount - 1) - 0.5) * Math.PI * 0.90;
      const sxr = Math.sin(aSlot), szr = Math.cos(aSlot);
      dummy.position.set(sxr * 0.041, 0.0025, szr * 0.041);
      dummy.rotation.set(0, aSlot, 0);
      dummy.updateMatrix();
      slotInst.setMatrixAt(i, dummy.matrix);
    }
  }
  barInst.instanceMatrix.needsUpdate = true;
  slotInst.instanceMatrix.needsUpdate = true;
  slugInst.instanceMatrix.needsUpdate = true;
  basketPivot.add(barInst, slotInst, slugInst);

  // =========================================================================
  // 4. CARRIAGE & PLATEN (carriage_platen)
  // =========================================================================
  const carriage = parts.carriage_platen;
  const platenY = 0.218;
  const platenZ = -0.095;

  addMesh(carriage, 'carriage_platen_rubber', new THREE.CylinderGeometry(0.0255, 0.0255, 0.276, 36), rubberMat, [0, platenY, platenZ], [0, 0, Math.PI / 2]);
  for (const sx of [-1, 1]) {
    addMesh(carriage, sx < 0 ? 'carriage_collar_l' : 'carriage_collar_r', new THREE.CylinderGeometry(0.0258, 0.0258, 0.010, 32), chromeMat, [sx * 0.143, platenY, platenZ], [0, 0, Math.PI / 2]);
  }
  addMesh(carriage, 'carriage_axle_shaft', new THREE.CylinderGeometry(0.0075, 0.0075, 0.408, 18), chromeMat, [0, platenY, platenZ], [0, 0, Math.PI / 2]);

  const knurlRibGeo = new THREE.CapsuleGeometry(.00051, .0121, 2, 5).rotateZ(Math.PI / 2);
  const knurlCount = 54;
  for (const sx of [-1, 1]) {
    const tag = sx < 0 ? 'left' : 'right';
    const kx = sx * 0.196;
    addMesh(carriage, `carriage_knob_hub_${tag}`, new THREE.CylinderGeometry(0.0125, 0.0145, 0.014, 24), chromeMat, [sx * 0.182, platenY, platenZ], [0, 0, Math.PI / 2]);
    addMesh(carriage, `carriage_knob_drum_${tag}`, new THREE.CylinderGeometry(0.0222, 0.0222, 0.016, 64), glossBlackMat, [kx, platenY, platenZ], [0, 0, Math.PI / 2]);
    addMesh(carriage, `carriage_knob_cap_${tag}`, new THREE.CylinderGeometry(0.012, 0.0145, 0.005, 24), chromeMat, [sx * 0.205, platenY, platenZ], [0, 0, Math.PI / 2]);

    const knurlInst = new THREE.InstancedMesh(knurlRibGeo, glossBlackMat, knurlCount);
    knurlInst.name = `carriage_knob_knurls_${tag}`;
    knurlInst.userData.explodeWithParent = true;
    for (let k = 0; k < knurlCount; k++) {
      const a = (k / knurlCount) * Math.PI * 2;
      dummy.position.set(kx, platenY + Math.cos(a) * 0.0223, platenZ + Math.sin(a) * 0.0223);
      dummy.rotation.set(a, 0, 0);
      dummy.updateMatrix();
      knurlInst.setMatrixAt(k, dummy.matrix);
    }
    knurlInst.instanceMatrix.needsUpdate = true;
    carriage.add(knurlInst);
  }

  addMesh(carriage, 'carriage_paper_bail_rod', new THREE.CylinderGeometry(0.0032, 0.0032, 0.300, 16), chromeMat, [0, platenY + 0.021, platenZ + 0.020], [0, 0, Math.PI / 2]);

  for (const sx of [-1, 1]) {
    const tag = sx < 0 ? 'l' : 'r';
    addMesh(carriage, `carriage_bail_roller_${tag}`, new THREE.CylinderGeometry(0.0066, 0.0066, 0.018, 20), rubberMat, [sx * 0.078, platenY + 0.021, platenZ + 0.020], [0, 0, Math.PI / 2]);
    for (const side of [-1, 1]) {
      addMesh(carriage, 'bail_roller_collar_' + tag + '_' + side,
        new THREE.CylinderGeometry(.00625, .00625, .0018, 22), chromeMat,
        [sx * .078 + side * .0091, platenY + .021, platenZ + .020], [0, 0, Math.PI / 2]);
    }
    addSlottedScrew(carriage, 'bail_hinge_' + tag, [sx * .157, platenY + .011, platenZ + .013],
      [0, sx * Math.PI / 2, 0], .0028);
    addMesh(carriage, `carriage_bail_arm_${tag}`, new THREE.BoxGeometry(0.005, 0.024, 0.024), chromeMat, [sx * 0.151, platenY + 0.012, platenZ + 0.011]);
  }

  addMesh(carriage, 'return_lever_pivot_boss', new THREE.CylinderGeometry(.0075, .0075, .0045, 24),
    chromeMat, [-.155, platenY + .010, platenZ - .012], [0, 0, Math.PI / 2]);
  addSlottedScrew(carriage, 'return_lever_pivot_screw', [-.158, platenY + .010, platenZ - .012],
    [0, -Math.PI / 2, 0], .0042);
  const leverCurve = new THREE.CatmullRomCurve3([
    new THREE.Vector3(-0.154, platenY + 0.010, platenZ - 0.012),
    new THREE.Vector3(-0.172, platenY + 0.032, platenZ - 0.002),
    new THREE.Vector3(-0.184, platenY + 0.034, platenZ + 0.024),
    new THREE.Vector3(-0.188, platenY + 0.022, platenZ + 0.048)
  ]);
  addMesh(carriage, 'carriage_return_lever_arm', new THREE.TubeGeometry(leverCurve, 24, 0.0034, 10, false), chromeMat);
  const paddleShape = roundedRectShape(THREE, 0.016, 0.028, 0.006);
  const paddleGeo = new THREE.ExtrudeGeometry(paddleShape, { depth: 0.003, bevelEnabled: true, bevelThickness: 0.0008, bevelSize: 0.0008, bevelSegments: 2 });
  addMesh(carriage, 'carriage_return_paddle', paddleGeo, chromeMat, [-0.189, platenY + 0.018, platenZ + 0.052], [0.25, -0.65, 0.10]);

  addMesh(carriage, 'carriage_right_lever', new THREE.BoxGeometry(0.004, 0.032, 0.011), chromeMat, [0.160, platenY + 0.024, platenZ + 0.006], [-0.30, 0, -0.15]);

  for (const sx of [-1, 1]) {
    addMesh(carriage, sx < 0 ? 'carriage_cheek_l' : 'carriage_cheek_r', new THREE.BoxGeometry(0.009, 0.050, 0.068), chromeMat, [sx * 0.152, platenY - 0.002, platenZ - 0.008]);
  }

  addMesh(carriage, 'carriage_rear_trough', new THREE.BoxGeometry(0.300, 0.048, 0.012), castIronMat, [0, platenY + 0.014, platenZ - 0.032], [-0.16, 0, 0], true);
  addMesh(carriage, 'carriage_rear_rail_inferred', new THREE.BoxGeometry(0.312, 0.012, 0.018), chromeMat, [0, platenY - 0.028, platenZ - 0.022]);
  for (const sx of [-1, 1]) {
    addMesh(carriage, sx < 0 ? 'carriage_rail_leg_l' : 'carriage_rail_leg_r', new THREE.BoxGeometry(0.014, 0.014, 0.024), chromeMat, [sx * 0.130, platenY - 0.024, platenZ - 0.020]);
  }

  // =========================================================================
  // 5. KEYBOARD (keyboard)
  // =========================================================================
  const kbd = parts.keyboard;

  const capProf = [
    new THREE.Vector2(0.0000, 0.0000),
    new THREE.Vector2(0.0094, 0.0000),
    new THREE.Vector2(0.0106, 0.0006),
    new THREE.Vector2(0.0108, 0.0046),
    new THREE.Vector2(0.0102, 0.0058),
    new THREE.Vector2(0.0089, 0.0058),
    new THREE.Vector2(0.0074, 0.0049),
    new THREE.Vector2(0.0035, 0.0047),
    new THREE.Vector2(0.0000, 0.0047)
  ];
  const keyCapGeo = new THREE.LatheGeometry(capProf, 22);
  const keyStemGeo = new THREE.CylinderGeometry(0.0014, 0.0014, 0.058, 8);

  // Read from the 1924 Underwood No. 5 close-up (Typewriters 101, image 4).
  // The columns are ordered from the typist's left toward the right.
  const keys = [
    ['BACK SPACE','2','3','4','5','6','7','8','9','0','-','TABULAR KEY'],
    ['Q','W','E','R','T','Y','U','I','O','P','¼ ½','SHIFT LOCK'],
    ['A','S','D','F','G','H','J','K','L',';','@'],
    ['SHIFT KEY','Z','X','C','V','B','N','M',',','.','/','SHIFT KEY'],
  ];
  const keyCount = keys.reduce((sum, row) => sum + row.length, 0);
  const atlasWidth = 2048;
  const atlas = inkTexture(atlasWidth, 512, (ctx) => {
    ctx.fillStyle = '#f1e8d3';
    ctx.fillRect(0, 0, atlasWidth, 512);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#252220';
    keys.forEach((row, r) => row.forEach((label, c) => {
      const x = 128 * c + 64;
      const y = 128 * r + 65;
      // The smooth resin insert has a faint optical tint at its rim.
      const resin = ctx.createRadialGradient(x - 7, y - 10, 10, x, y, 64);
      resin.addColorStop(0, '#f6eedc');
      resin.addColorStop(.70, '#efe5cf');
      resin.addColorStop(1, '#ddccab');
      ctx.fillStyle = resin;
      ctx.fillRect(c * 128, r * 128, 128, 128);
      ctx.fillStyle = '#252220';
      const words = label.split(' ');
      if (words.length === 1) {
        ctx.font = '61px Arial';
        ctx.fillText(label, x, y);
      } else {
        ctx.font = 'bold 18px Georgia';
        ctx.fillText(words[0], x, y - 10, 86);
        ctx.fillText(words[1], x, y + 12, 86);
      }
    }));
  });
  const keyFaceMaterial = ivoryMat.clone();
  keyFaceMaterial.roughness = .235;
  keyFaceMaterial.name = 'Ivory key inserts with historic legends';
  keyFaceMaterial.color.setHex(0xffffff);
  keyFaceMaterial.map = atlas;
  const keyInst = new THREE.InstancedMesh(keyCapGeo, chromeMat, keyCount);
  keyInst.name = 'keyboard_nickel_key_rings';
  keyInst.castShadow = keyInst.receiveShadow = true;
  const stemInst = new THREE.InstancedMesh(keyStemGeo, cavityDarkMat, keyCount);
  stemInst.name = 'keyboard_key_stems';
  stemInst.castShadow = true;
  const disc = new THREE.CircleGeometry(.00879, 24).rotateX(-Math.PI / 2);
  const position = disc.attributes.position;
  const discUv = disc.attributes.uv;
  const coordinates = [], index = [], uv = [];
  const point = new THREE.Vector3();
  let k = 0;
  const rowOffsets = [-.002, .006, .002, .001];
  for (const [r, row] of keys.entries()) {
    const z = .056 + r * .0255;
    const y = .095 - r * .0135;
    for (const [c, label] of row.entries()) {
      const x = (c - (row.length - 1) / 2) * .02415 + rowOffsets[r];
      const wide = label === 'SHIFT KEY' ? 1.08 : 1;
      dummy.position.set(x, y, z);
      dummy.rotation.set(.08, 0, 0);
      dummy.scale.set(wide, 1, wide);
      dummy.updateMatrix();
      keyInst.setMatrixAt(k, dummy.matrix);
      for (let i = 0; i < position.count; i++) {
        point.fromBufferAttribute(position, i);
        point.y += .00528;
        point.applyMatrix4(dummy.matrix);
        coordinates.push(point.x, point.y, point.z);
        uv.push((c * 128 + 6 + discUv.getX(i) * 116) / atlasWidth,
          1 - (r * 128 + 6 + (1 - discUv.getY(i)) * 116) / 512);
      }
      for (let i = 0; i < disc.index.count; i++) index.push(k * position.count + disc.index.getX(i));
      dummy.position.set(x, y - .028, z - .002);
      dummy.rotation.set(0, 0, 0);
      dummy.scale.setScalar(1);
      dummy.updateMatrix();
      stemInst.setMatrixAt(k++, dummy.matrix);
    }
  }
  disc.dispose();
  const faces = new THREE.BufferGeometry();
  faces.setAttribute('position', new THREE.Float32BufferAttribute(coordinates, 3));
  faces.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
  faces.setIndex(index);
  faces.computeVertexNormals();
  addMesh(kbd, 'keyboard_printed_key_inserts', faces, keyFaceMaterial);
  keyInst.instanceMatrix.needsUpdate = stemInst.instanceMatrix.needsUpdate = true;
  kbd.add(keyInst, stemInst);

  const sbShape = roundedRectShape(THREE, 0.184, 0.0175, 0.0075);
  const sbGeo = new THREE.ExtrudeGeometry(sbShape, {
    depth: 0.0085, bevelEnabled: true, bevelThickness: 0.0018, bevelSize: 0.0015, bevelSegments: 3, curveSegments: 16
  });
  sbGeo.rotateX(Math.PI / 2);
  addMesh(kbd, 'keyboard_spacebar', sbGeo, glossBlackMat, [0, 0.036, 0.153]);
  for (const sx of [-1, 1]) {
    addMesh(kbd, sx < 0 ? 'keyboard_spacebar_arm_l' : 'keyboard_spacebar_arm_r', new THREE.BoxGeometry(0.005, 0.012, 0.042), cavityDarkMat, [sx * 0.064, 0.024, 0.135], [0.22, 0, 0]);
  }

  // =========================================================================
  // 6. PAPER SHEET (paper_sheet)
  // =========================================================================
  const paper = parts.paper_sheet;
  const rPap = 0.0262;
  const papW = 0.208;
  const papPts = [];
  for (let i = 0; i <= 14; i++) {
    const ang = Math.PI * 1.15 - (i / 14) * Math.PI * 0.98;
    papPts.push([platenZ + Math.cos(ang) * rPap, platenY + Math.sin(ang) * rPap]);
  }
  const topLen = 0.118;
  const last = papPts[papPts.length - 1];
  const tilt = -0.17;
  for (let i = 1; i <= 20; i++) {
    const t = i / 20;
    const d = t * topLen;
    papPts.push([last[0] + Math.sin(tilt) * d - .016 * t * t,
      last[1] + Math.cos(tilt) * d - .008 * t ** 3]);
  }
  const pPos = [], pIdx = [], pUv = [];
  const columnsOnPage = 24;
  for (const [i, [pz, py]] of papPts.entries()) {
    const t = Math.max(0, (i - 14) / 20);
    for (let c = 0; c <= columnsOnPage; c++) {
      const u = c / columnsOnPage;
      const side = 2 * u - 1;
      pPos.push(side * papW / 2, py - .0024 * side * side * t,
        pz + .0037 * side * side * t * t + .0011 * side * t ** 3);
      pUv.push(u, i / (papPts.length - 1));
      if (i < papPts.length - 1 && c < columnsOnPage) {
        const a = i * (columnsOnPage + 1) + c;
        const b = a + 1, d = a + columnsOnPage + 1;
        pIdx.push(a, b, d, b, d + 1, d);
      }
    }
  }
  const paperGeo = new THREE.BufferGeometry();
  paperGeo.setAttribute('position', new THREE.Float32BufferAttribute(pPos, 3));
  paperGeo.setAttribute('uv', new THREE.Float32BufferAttribute(pUv, 2));
  paperGeo.setIndex(pIdx);
  paperGeo.computeVertexNormals();
  const printedPaper = paperMat.clone();
  printedPaper.name = 'Typing paper — demonstration sheet';
  printedPaper.side = THREE.FrontSide;
  printedPaper.color.setHex(0xffffff);
  printedPaper.map = inkTexture(1024, 1024, (ctx, w, h) => {
    ctx.fillStyle = '#eee3c8'; ctx.fillRect(0, 0, w, h);
    ctx.font = '30px "Courier New", monospace';
    ctx.textBaseline = 'top';
    const lines = ['THE MORNING EDITION', '', 'The office is quiet before nine.',
      'A fresh sheet is rolled into place.', 'Each letter leaves its own impression.',
      '', 'Typed on a four-row standard machine.'];
    lines.forEach((line, row) => {
      ctx.fillStyle = row % 2 ? '#3b352b' : '#342e25';
      ctx.fillText(line, 110, 81 + row * 44);
    });
  });
  addMesh(paper, 'paper_sheet_typed_front', paperGeo, printedPaper);
  const reverse = paperGeo.clone();
  const reverseIndex = pIdx.slice();
  for (let i = 0; i < reverseIndex.length; i += 3) {
    [reverseIndex[i + 1], reverseIndex[i + 2]] = [reverseIndex[i + 2], reverseIndex[i + 1]];
  }
  reverse.setIndex(reverseIndex);
  reverse.computeVertexNormals();
  paperMat.side = THREE.FrontSide;
  addMesh(paper, 'paper_sheet_blank_back', reverse, paperMat);

  function setExplode(amount = 0) {
    for (const def of PART_DEFINITIONS) {
      const g = parts[def.id];
      const d = def.explodeDir;
      g.position.set(d[0] * amount, d[1] * amount, d[2] * amount);
    }
  }

  root.userData.sculptRuntime = {
    version: '1.0.0',
    pass: 'optimization-pass',
    partDefinitions: PART_DEFINITIONS,
    setExplode,
    getPartIds: () => PART_DEFINITIONS.map((d) => d.id),
    dispose: () => {
      const materials = new Set();
      const geometries = new Set();
      const textures = new Set();
      root.traverse(obj => {
        if (!obj.isMesh) return;
        geometries.add(obj.geometry);
        for (const material of Array.isArray(obj.material) ? obj.material : [obj.material]) {
          materials.add(material);
          for (const channel of ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'aoMap']) {
            if (material[channel]) textures.add(material[channel]);
          }
        }
      });
      for (const geometry of geometries) geometry.dispose();
      for (const material of materials) material.dispose();
      for (const texture of textures) texture.dispose();
    }
  };

  // Keep direct runtime access without serializing complete Object3Ds into GLB extras.
  Object.defineProperty(root.userData.sculptRuntime, 'parts', { value: parts });
  applyObservedFinishes(THREE, root, 1920);
  return root;
}
