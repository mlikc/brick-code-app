import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/brick_part.dart';
import '../models/part_geometry.dart';
import '../services/brick_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/blueprint_canvas.dart';
import '../widgets/part_image_view.dart';
import 'blueprint_viewer_screen.dart';

class PartDetailScreen extends StatefulWidget {
  final BrickPart part;
  final BrickRepository repo;

  const PartDetailScreen({
    super.key,
    required this.part,
    required this.repo,
  });

  @override
  State<PartDetailScreen> createState() => _PartDetailScreenState();
}

class _PartDetailScreenState extends State<PartDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late BrickColor _selectedColor;
  late PartGeometry _geometry;

  PartImageSource _imageSource = PartImageSource.gobricks;
  int _bgMode = 0; // 0: light, 1: blueprint, 2: dark

  BlueprintViewMode _bpMode = BlueprintViewMode.all;
  BlueprintPalette _bpPalette = BlueprintPalette.classicBlue;
  bool _showGrid = true;
  bool _showDimensions = true;
  bool _showLdu = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _selectedColor = widget.repo.colorByGds(widget.part.defaultColorId);
    _geometry = PartGeometry.fromPart(widget.part);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _copy(String label, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制$label：$text'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _attachLocalBlueprint() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('网页预览模式暂不支持导入本地图纸，请在安卓手机中使用')),
      );
      return;
    }
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
      );
      if (result.isEmpty) return;
      final picked = result.first;
      final srcPath = picked.path;
      if (srcPath == null) return;

      final appDir = await getApplicationDocumentsDirectory();
      final bpDir = Directory('${appDir.path}/blueprints');
      if (!bpDir.existsSync()) {
        bpDir.createSync(recursive: true);
      }

      final ext = (picked.extension ?? 'png').toLowerCase();
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final destPath = '${bpDir.path}/${id}_${widget.part.gdsId}.$ext';
      await File(srcPath).copy(destPath);

      final bp = SavedBlueprint(
        id: id,
        title: picked.name,
        filePath: destPath,
        fileType: ext == 'pdf' ? 'pdf' : 'image',
        linkedPartId: widget.part.gdsId,
        createdAt: DateTime.now().toIso8601String().substring(0, 10),
      );
      await widget.repo.addBlueprint(bp);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已关联图纸：${bp.title}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入图纸失败：$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    return ListenableBuilder(
      listenable: widget.repo,
      builder: (context, _) {
        final isFav = widget.repo.isFavorite(part.gdsId);
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  part.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17),
                ),
                Text(
                  '${part.gdsId}  ⇄  LEGO ${part.legoId}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.gobricksOrange,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => widget.repo.toggleFavorite(part.gdsId),
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFav ? AppColors.legoGold : null,
                ),
                tooltip: isFav ? '取消收藏' : '收藏',
              ),
              IconButton(
                onPressed: _attachLocalBlueprint,
                icon: const Icon(Icons.attach_file_rounded),
                tooltip: '关联本地图纸',
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(icon: Icon(Icons.view_in_ar_rounded, size: 19), text: '零件样式'),
                Tab(icon: Icon(Icons.architecture_rounded, size: 19), text: '工程图纸'),
                Tab(icon: Icon(Icons.tune_rounded, size: 19), text: '规格与色号'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildStyleTab(part),
              _buildBlueprintTab(part),
              _buildSpecsTab(part),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStyleTab(BrickPart part) {
    final bgColor = switch (_bgMode) {
      1 => const Color(0xFF0E4A82),
      2 => const Color(0xFF141E2B),
      _ => Colors.white,
    };

    final quickColors = widget.repo.colors
        .where((c) => !c.isTrans && c.gds != 'xxx')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Hero interactive image viewer
        Container(
          height: 290,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (_bgMode == 1)
                Positioned.fill(
                  child: CustomPaint(painter: _MiniGridPainter()),
                ),
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.7,
                  maxScale: 4.5,
                  child: Center(
                    child: SizedBox(
                      width: 240,
                      height: 240,
                      child: PartImageView(
                        part: part,
                        color: _selectedColor,
                        source: _imageSource,
                        padding: 12,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: _selectedColor.solidColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_selectedColor.nameZh} · ${part.fullGdsCode(_selectedColor.gds)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CircleToggle(
                      tooltip: '白底',
                      active: _bgMode == 0,
                      color: Colors.white,
                      onTap: () => setState(() => _bgMode = 0),
                    ),
                    const SizedBox(width: 6),
                    _CircleToggle(
                      tooltip: '蓝图底',
                      active: _bgMode == 1,
                      color: const Color(0xFF0E4A82),
                      onTap: () => setState(() => _bgMode = 1),
                    ),
                    const SizedBox(width: 6),
                    _CircleToggle(
                      tooltip: '深色底',
                      active: _bgMode == 2,
                      color: const Color(0xFF141E2B),
                      onTap: () => setState(() => _bgMode = 2),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    '双指缩放 / 拖动查看细节',
                    style: TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Image Source switch
        SegmentedButton<PartImageSource>(
          segments: const [
            ButtonSegment(
              value: PartImageSource.gobricks,
              icon: Icon(Icons.storefront_rounded, size: 17),
              label: Text('高德斯渲染图'),
            ),
            ButtonSegment(
              value: PartImageSource.rebrickable,
              icon: Icon(Icons.layers_rounded, size: 17),
              label: Text('LDraw / 乐高图'),
            ),
          ],
          selected: {_imageSource},
          onSelectionChanged: (set) =>
              setState(() => _imageSource = set.first),
        ),
        const SizedBox(height: 14),
        // Quick copy ID bar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '快捷复制编号',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _CopyTile(
                        title: '高德斯货号',
                        value: part.gdsId,
                        accent: AppColors.gobricksOrange,
                        onTap: () => _copy('高德斯货号', part.gdsId),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CopyTile(
                        title: '乐高设计号',
                        value: part.legoId,
                        accent: const Color(0xFFB37E00),
                        onTap: () => _copy('乐高零件号', part.legoId),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _CopyTile(
                  title: '带色号高德斯完整编号（当前色）',
                  value: part.fullGdsCode(_selectedColor.gds),
                  accent: AppColors.blueprintBlue,
                  onTap: () => _copy(
                    '完整货号',
                    part.fullGdsCode(_selectedColor.gds),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Live Color Switcher
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '实时换色预览',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'GDS ${_selectedColor.gds} · LEGO ${_selectedColor.lego.isEmpty ? "-" : _selectedColor.lego}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.blueprintBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: quickColors.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final c = quickColors[index];
                      final selected = c.gds == _selectedColor.gds;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedColor = c),
                        child: Column(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: c.solidColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? AppColors.blueprintBlue
                                      : (c.needsDarkBorder
                                          ? Colors.grey.shade400
                                          : Colors.transparent),
                                  width: selected ? 3 : 1,
                                ),
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: c.needsDarkBorder
                                          ? Colors.black
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.gds,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBlueprintTab(BrickPart part) {
    final linked = widget.repo.blueprintsForPart(part);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // View selector
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _bpChip('四视图总览', BlueprintViewMode.all),
              _bpChip('俯视图 Top', BlueprintViewMode.top),
              _bpChip('正视图 Front', BlueprintViewMode.front),
              _bpChip('侧视图 Side', BlueprintViewMode.side),
              _bpChip('等轴测 Iso', BlueprintViewMode.iso),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Interactive CAD canvas
        SizedBox(
          height: 350,
          child: InteractiveViewer(
            minScale: 0.9,
            maxScale: 4.0,
            child: BlueprintCanvas(
              part: part,
              geometry: _geometry,
              mode: _bpMode,
              palette: _bpPalette,
              showGrid: _showGrid,
              showDimensions: _showDimensions,
              showLdu: _showLdu,
            ),
          ),
        ),
        const SizedBox(height: 10),
        // CAD controls
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('网格'),
                  selected: _showGrid,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) => setState(() => _showGrid = v),
                ),
                FilterChip(
                  label: const Text('尺寸标注'),
                  selected: _showDimensions,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) => setState(() => _showDimensions = v),
                ),
                FilterChip(
                  label: Text(_showLdu ? '单位: LDU' : '单位: mm'),
                  selected: _showLdu,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) => setState(() => _showLdu = v),
                ),
                const SizedBox(width: 4),
                _CircleToggle(
                  tooltip: '经典蓝图',
                  active: _bpPalette == BlueprintPalette.classicBlue,
                  color: const Color(0xFF0E4A82),
                  onTap: () =>
                      setState(() => _bpPalette = BlueprintPalette.classicBlue),
                ),
                _CircleToggle(
                  tooltip: '白底图纸',
                  active: _bpPalette == BlueprintPalette.whitePaper,
                  color: Colors.white,
                  onTap: () =>
                      setState(() => _bpPalette = BlueprintPalette.whitePaper),
                ),
                _CircleToggle(
                  tooltip: '暗夜 CAD',
                  active: _bpPalette == BlueprintPalette.darkCad,
                  color: const Color(0xFF0B131E),
                  onTap: () =>
                      setState(() => _bpPalette = BlueprintPalette.darkCad),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Dimension summary table
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '标准工程尺寸换算',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _SpecRow('几何特征', _geometry.shapeLabel),
                _SpecRow('颗粒规格', _geometry.dimensionSummary),
                _SpecRow(
                  '公制尺寸 (mm)',
                  '${_geometry.widthMm.toStringAsFixed(1)} × ${_geometry.lengthMm.toStringAsFixed(1)} × ${_geometry.heightMm.toStringAsFixed(1)} mm',
                ),
                _SpecRow(
                  'LDraw 单位',
                  '${_geometry.widthLdu} × ${_geometry.lengthLdu} × ${_geometry.heightLdu} LDU',
                ),
                const SizedBox(height: 6),
                Text(
                  '注：标准示意三视图根据零件规格与类别自动生成，1 颗粒距 = 8.0 mm = 20 LDU，1 板高 = 3.2 mm，1 砖高 = 9.6 mm。',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.58),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Linked local blueprints
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '关联的本地图纸 / PDF',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _attachLocalBlueprint,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('添加图纸'),
                    ),
                  ],
                ),
                if (linked.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '暂未关联 PDF 或图片图纸，点击右上角即可导入手机里的工程图或拼搭说明书。',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                      ),
                    ),
                  )
                else
                  ...linked.map(
                    (bp) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        bp.isPdf
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_rounded,
                        color: bp.isPdf
                            ? AppColors.gobricksOrange
                            : AppColors.blueprintBlue,
                      ),
                      title: Text(
                        bp.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('导入日期：${bp.createdAt}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BlueprintViewerScreen(bp: bp),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bpChip(String label, BlueprintViewMode mode) {
    final selected = _bpMode == mode;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _bpMode = mode),
      ),
    );
  }

  Widget _buildSpecsTab(BrickPart part) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '零件核心参数',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _SpecRow('中文名称', part.displayName),
                if (part.nameEn.isNotEmpty) _SpecRow('英文名称', part.nameEn),
                _SpecRow('高德斯货号', part.gdsId),
                _SpecRow('高德斯产品 ID', part.productId),
                _SpecRow('乐高设计号', part.legoId),
                if (part.aliases.isNotEmpty)
                  _SpecRow('兼容旧版/别名号', part.aliases.join(', ')),
                _SpecRow('分类目录', part.category),
                if (part.lddCode.isNotEmpty) _SpecRow('LDD 分类码', part.lddCode),
                _SpecRow(
                  '参考单价',
                  part.price > 0 ? '¥${part.price.toStringAsFixed(2)}' : '暂无报价',
                ),
                _SpecRow(
                  '单件克重',
                  part.weight > 0 ? '${part.weight.toStringAsFixed(3)} g' : '暂无',
                ),
                _SpecRow(
                  '货架状态',
                  part.isOnShelf ? '在售 / 现货参考' : part.shelfState,
                ),
                if (part.inventory > 0)
                  _SpecRow('历史库存参考', '${part.inventory} 件'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '外部资料与官方检索',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(
                          'https://rebrickable.com/parts/${part.legoId}/',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Rebrickable 详情'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(
                          'https://www.bricklink.com/v2/catalog/catalogitem.page?P=${part.legoId}',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('BrickLink 零件页'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '当前色号对照（点击下方色块可切换）',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                ...widget.repo.colors.map((c) {
                  final isSel = c.gds == _selectedColor.gds;
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    selected: isSel,
                    selectedTileColor:
                        AppColors.blueprintBlue.withValues(alpha: 0.08),
                    leading: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: c.color,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: c.needsDarkBorder
                              ? Colors.grey.shade400
                              : Colors.black12,
                        ),
                      ),
                    ),
                    title: Text(
                      '${c.nameZh} (${c.nameEn})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '高德斯: ${c.gds} · 乐高: ${c.lego.isEmpty ? "-" : c.lego} · BL: ${c.bl.isEmpty ? "-" : c.bl}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      onPressed: () =>
                          _copy('带色号货号', part.fullGdsCode(c.gds)),
                    ),
                    onTap: () {
                      setState(() => _selectedColor = c);
                      _tabController.animateTo(0);
                    },
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CopyTile extends StatelessWidget {
  final String title;
  final String value;
  final Color accent;
  final VoidCallback onTap;

  const _CopyTile({
    required this.title,
    required this.value,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: accent.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.copy_rounded, size: 16, color: accent),
          ],
        ),
      ),
    );
  }
}

class _CircleToggle extends StatelessWidget {
  final String tooltip;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _CircleToggle({
    required this.tooltip,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? AppColors.gobricksOrange : Colors.grey.shade400,
              width: active ? 2.6 : 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecRow extends StatelessWidget {
  final String label;
  final String value;

  const _SpecRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x28A7D3FF)
      ..strokeWidth = 0.7;
    for (double x = 0; x < size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
