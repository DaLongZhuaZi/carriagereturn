# 1920s 直立式打字机细节清单

基底 `405344e`，试点分支 `3d-detail-1920s`。工作范围为 1920s 模型及其查看器验真。

## 参考证据

| 证据 | 用途 |
|---|---|
| [仓库键区参考](../../../assets/images/machines/1920s-upright-keyboard.jpg) | 键圈、圆帽、浅色字面、前盖铭牌和紧固件位置。参考字面是空的。 |
| [仓库字车参考](../../../assets/images/machines/1920s-upright-carriage.jpg) | 压纸横杆、压纸轮、侧端滚花手轮、换行拨杆、色带轴和纸张绕滚筒的轮廓。 |
| [Museums Victoria，1924 年 Underwood No. 5 实物，五视图](https://collections.museumsvictoria.com.au/items/388645) | 黑色涂装、镀层配件、四排 QWERTY、圆形金属键圈、浅底深字。 |
| [Science Museum Group，Underwood No. 5 实物](https://collection.sciencemuseumgroup.org.uk/objects/co38184/underwood-typewriter-no-5-made-in-nyc-early-20th-century.) | 黑机架与外露机构、镀件反光、黑橡胶滚筒。 |
| [Smithsonian，Underwood No. 5](https://collections.si.edu/search/detail/edanmdm:nmah_998217?print=yes) | 馆藏记录确认黑珐琅、镀镍键圈和字车配件。 |

## E1 几何与印字

- 键面按实物 QWERTY 与仓库 [按键中心标定](../../../assets/images/machines/1920s-upright-keymap.json) 放置。原 3D 排列为 44 个占位，项目参考键区是 43 个（11／10／11／11）。第二排以 10 个已核对的字母落位。无法确认的符号可留空并记录。
- 为圆键增加薄镀镍环与略低的字面层。印字靠不透明程序化贴图，横向读字方向从打字人位置确认。
- 对照现有件补足螺丝槽、铆钉、前铭牌边框、拨杆座、色带轴和压纸杆支座。手轮使用细密、有圆角的真实滚花几何。
- 素色纸改为带样张打字的双面纸，核对绕滚筒的弯折和自然拱曲。样张使用自写文本。
- 保留六大部件原层级。界面用「字臂组」，其余按实际功能命名。

## E2 材质

- 黑色铸件使用低幅、细尺度程序皱纹漆，涂层表现为电介质。顶盖留有更平顺的高光。
- 镀件与拉丝字臂组使用独立金属粗糙度。黄铜铭牌、黑色滚筒与压纸轮各自体现不同反光。
- 浅色键面以树脂层的柔和高光与轻微色深表现胶木观感。镀镍键圈靠独立几何反射。
- 磨损、包浆和边角露底留待后续批次。

## E3 验真

走现有模型侧重导出管线，验证六节点、贴图内嵌及浏览器往返。收藏详情页在双机采集 1920s hero 和点选，记录实际包体与帧率。

### E1 键位复核

[1924 年收藏实物键盘近照，第 4 张](https://www.typewriters101.com/store/p725/1924_Underwood_No._5.html) 提供可读的键面。最终按这一实物的 47 个位置复原四排。数字从 2 开始，左右功能键按近照落位。仓库 43 键标定用于比较外观，未作为完整字面依据。只写可确认的主印字，模糊的上档符号省略。纸样为自写展示文案。
