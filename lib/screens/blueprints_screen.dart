import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/brick_part.dart';
import '../models/part_geometry.dart';
import '../services/brick_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/blueprint_canvas.dart';
import 'blueprint_viewer_screen.dart';
import 'part_detail_screen.dart';

class BlueprintsScreen extends StatefulWidget {
  final BrickRepository repo;

  const BlueprintsScreen({super.key, required this.repo});

  @override
  State<BlueprintsScreen> createState() => _BlueprintsScreenState();
}

class _BlueprintsScreenState extends State<BlueprintsScreen> {
  final _setNoCtrl = TextEditingController();

  @override
  void dispose() {
    _setNoCtrl.dispose();
    super.dispose();
  }

  Future<void> _importBlueprint() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('网页预览模式暂不支持导入本地文件，请在安卓手机中使用')),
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
      if (!bpDir.existsSync()) bpDir.createSync(recursive: true);

      final ext = (picked.extension ?? 'pdf').toLowerCase();
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final destPath = '${bpDir.path}/$id.$ext';
      await File(srcPath).copy(destPath);

      final bp = SavedBlueprint(
        id: id,
        title: picked.name,
        filePath: destPath,
        fileType: ext == 'pdf' ? 'pdf' : 'image',
        createdAt: DateTime.now().toIso8601String().substring(0, 10),
      );
      await widget.repo.addBlueprint(bp);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已导入图纸：${bp.title}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入失败：$e')),
      );
    }
  }

  Future<void> _openLegoInstructions() async {
    final setNo = _setNoCtrl.text.trim();
    if (setNo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入乐高套装编号，例如 42172、10316')),
      );
      return;
    }
    final uri = Uri.parse(
      'https://www.lego.com/zh-cn/service/buildinginstructions/$setNo',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repo,
      builder: (context, _) {
        final bps = widget.repo.blueprints;
        final featuredIds = ['3001', '3023', '3039', '3700', '32062', '32524'];
        final refParts = <BrickPart>[];
        for (final id in featuredIds) {
          final found = widget.repo.searchLocal(id);
          if (found.isNotEmpty) refParts.add(found.first);
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('图纸库与工程基准'),
            actions: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _importBlueprint,
                icon: const Icon(Icons.upload_file_rounded, size: 17),
                label: const Text('导入图纸'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              // LEGO Official Instructions lookup card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.menu_book_rounded,
                            color: AppColors.blueprintBlue,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            '乐高官方拼搭说明书直达',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _setNoCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                hintText: '输入套装编号，如 42172、10316',
                                isDense: true,
                              ),
                              onSubmitted: (_) => _openLegoInstructions(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _openLegoInstructions,
                            child: const Text('查图纸'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Local imported blueprints
              Row(
                children: [
                  const Text(
                    '我的本地图纸（PDF / 图片）',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${bps.length} 份',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (bps.isEmpty)
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _importBlueprint,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 26,
                        horizontal: 16,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.note_add_rounded,
                            size: 38,
                            color: AppColors.blueprintBlue.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '点击导入手机里的 PDF 或图片图纸',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '支持离线多页翻阅 PDF 说明书与双指缩放查看高清图片',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                ...bps.map(
                  (bp) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: (bp.isPdf
                                    ? AppColors.gobricksOrange
                                    : AppColors.blueprintBlue)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            bp.isPdf
                                ? Icons.picture_as_pdf_rounded
                                : Icons.image_rounded,
                            color: bp.isPdf
                                ? AppColors.gobricksOrange
                                : AppColors.blueprintBlue,
                          ),
                        ),
                        title: Text(
                          bp.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${bp.isPdf ? "PDF 多页图纸" : "图片图纸"} · ${bp.createdAt}'
                          '${bp.linkedPartId.isNotEmpty ? " · 关联 ${bp.linkedPartId}" : ""}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => widget.repo.removeBlueprint(bp.id),
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BlueprintViewerScreen(bp: bp),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              // Built-in engineering standard card
              const Text(
                '标准积木工程单位速查',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E4A82),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF4C95DC)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LEGO / GoBricks 通用公制基准',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _UnitBadge('1 颗粒距 (1P)', '8.0 mm', '20 LDU'),
                        _UnitBadge('1 薄板高 (1PL)', '3.2 mm', '8 LDU'),
                        _UnitBadge('1 标准砖 (3PL)', '9.6 mm', '24 LDU'),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      '凸点外径 Ø4.8 mm · 凸点高 1.7 mm · 标准壁厚 1.5 mm · 科技孔距 8.0 mm',
                      style: TextStyle(
                        color: Color(0xFFC9E3FF),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '经典常用零件工程图纸卡',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.92,
                ),
                itemCount: refParts.length,
                itemBuilder: (context, index) {
                  final p = refParts[index];
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PartDetailScreen(part: p, repo: widget.repo),
                        ),
                      );
                    },
                    child: BlueprintCanvas(
                      part: p,
                      geometry: PartGeometry.fromPart(p),
                      mode: BlueprintViewMode.iso,
                      showDimensions: false,
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}

class _UnitBadge extends StatelessWidget {
  final String label;
  final String mm;
  final String ldu;

  const _UnitBadge(this.label, this.mm, this.ldu);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(color: Color(0xFFBBDDFC), fontSize: 10),
            ),
            const SizedBox(height: 2),
            Text(
              mm,
              style: const TextStyle(
                color: Color(0xFFFFD86B),
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              ldu,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
