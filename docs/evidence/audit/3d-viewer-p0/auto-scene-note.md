# E1 · 自动场景（Auto Scene）实测：双机空白

日期：2026-12-03
构建：3d-viewer-p0 分支，`assembleHap` signed HAP，双机安装。

## 做法

按官方 Component3D 文档的 Auto Scene 用法，直接把 GLB 资源交给组件，不创建 Scene 对象：

```ts
private autoOptions: SceneOptions = {
  scene: $rawfile('3d/1920s-upright.glb'),
  modelType: ModelType.SURFACE,
};
// build: Component3D(this.autoOptions).width('100%').height('100%')
```

## 结果

- 平板 MLR-AL10：hero 区只剩底色 `#241c16`，模型不可见（`docs/shots/5066_p0_e1_auto_tablet.jpeg`）。
- 手机 ADA-AL00U：同样空白（`docs/shots/5067_p0_e1_auto_phone.jpeg`）。
- 改 `ModelType.TEXTURE` 再测：仍空白（`docs/shots/5068_p0_e1_auto_texture_tablet.jpeg`）。
- 等待 15 秒后重拍仍空白，排除加载未完成。

## hilog（双机一致）

```
E C01402/.../ohos_lume: shader file not found (3dshaders://shader/core3d_dm_fw_reflection_plane_bl.frag.spv)
E C01402/.../ohos_lume: Failed to load shader : 3dshaders://shader/core3d_dm_fw.vert.spv ...
E C0143D/.../lume_widget: load system graph <private> error <private>
E C0143D/.../lume_widget: LoadAndImport() Loaded '<private>' with errors:
E C0143D/.../lume_widget: 3D environment model load fail
```

## 结论（回答 D2 条件分支与 P0 验证项 7）

1. **Auto Scene 在双机均无法出图**：框架默认环境/着色器资源加载失败，组件初始化了 lume，
   但没有可用的相机/灯光/环境，渲染结果为空。不是模型路径问题（同一路径在自定义场景下可加载）。
2. **Auto Scene 不暴露节点操作**：官方文档明确 Auto Scene 的 `scene` 参数只接受资源路径，
   相机、光源、交互均由框架内部管理，页面拿不到 `Scene` 对象，因此无法 `getNodeByPath`、
   改 `visible` 或访问材质。D2 的「Auto Scene 是否满足爆炸／高亮节点操作」答案是否定的。
3. **取舍定稿：主链必须走 Custom Scene**。E2 起已切自定义场景（Scene.load + createCamera +
   createLight + 手动手势），双机可出图、可交互。Auto Scene 只保留为「框架能力不可用」的实测记录，
   P1 不再尝试。

## 备注

自动场景的空白与模型本身无关：同一份交付 GLB 在自定义场景下也会因
`EXT_mesh_gpu_instancing` 等原因被拒绝（见 `probe-matrix.md`）；P0 交互验证使用转换件。
