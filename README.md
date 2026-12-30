# 砖码通（Brick Code App）

高德斯（GoBricks）与乐高（LEGO）零件号双向查询、零件样式实时换色预览、工程三视图图纸与色号对照 Android App（Flutter + Material 3）。

## 下载安装

点击直接下载：[brick-code-app-v1.0.0.apk](https://github.com/mlikc/brick-code-app/raw/downloads/brick-code-app-v1.0.0.apk)（约 50 MB），下载后发送到安卓手机直接安装即可。

## 主要功能

- **查零件（离线秒查 + 联网补全）**：内置 839 款高德斯 GDS 零件及 211 个乐高兼容别名号，支持按乐高号（`3001`）、高德斯号（`GDS-542`、`GDS-542-080`）、中文/英文名检索，离线未收录时可一键联网查询高德斯官方接口并自动缓存。
- **零件样式图与实时换色**：支持高德斯官方渲染图 / LDraw 3D 渲染图切换、双指缩放、白底/蓝图底/深色底切换及色卡实时换色预览；离线或缺失图片时自动回退至 3D 等轴测矢量图。
- **工程图纸与本地 PDF 阅览**：自动生成标准公制四视图（俯视 / 正视 / 侧视 / 等轴测，`mm` / `LDU` 双单位）；支持导入手机本地 PDF 与图片图纸并通过原生 Android `PdfRenderer` 离线翻页阅览。
- **54 色对照表、批量转换与收藏导出**：内置高德斯 ↔ 乐高 ↔ BrickLink ↔ LDraw 54 色对照表；支持多行 `编号, 数量` 批量互转、估算参考总价及一键导出 CSV。

## 本地构建

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
