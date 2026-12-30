import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../services/brick_repository.dart';
import '../services/part_recognition_service.dart';
import '../theme/app_theme.dart';
import '../widgets/part_card.dart';
import 'part_detail_screen.dart';

class PhotoScanScreen extends StatefulWidget {
  final BrickRepository repo;

  const PhotoScanScreen({super.key, required this.repo});

  @override
  State<PhotoScanScreen> createState() => _PhotoScanScreenState();
}

class _PhotoScanScreenState extends State<PhotoScanScreen> {
  final _picker = ImagePicker();

  File? _imageFile;
  ui.Image? _decodedImage;
  Uint8List? _rgbaBytes;

  bool _aiLoading = false;
  bool _ocrLoading = false;
  String? _aiError;
  String? _ocrError;

  BrickognizeResult? _aiResult;
  OcrResult? _ocrResult;

  final Map<String, BrickPart> _matchedParts = {};
  BrickColor? _sampledColor;
  Offset? _sampleNormPoint;
  bool _showRawText = false;

  @override
  void dispose() {
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _pickAndScan(ImageSource source) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('网页预览暂不支持调用相机识别，请在安卓手机中使用')),
      );
      return;
    }
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 88,
      );
      if (picked == null) return;

      final file = File(picked.path);
      _decodedImage?.dispose();
      setState(() {
        _imageFile = file;
        _decodedImage = null;
        _rgbaBytes = null;
        _aiResult = null;
        _ocrResult = null;
        _aiError = null;
        _ocrError = null;
        _matchedParts.clear();
        _sampledColor = null;
        _sampleNormPoint = null;
        _aiLoading = true;
        _ocrLoading = true;
      });

      // Decode image bytes for tap-to-sample color matching
      _preparePixelSampler(file);

      // Run AI visual classification and offline OCR in parallel
      await Future.wait([
        _runVisualAi(file),
        _runOfflineOcr(file),
      ]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiLoading = false;
        _ocrLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('获取图片失败：$e')),
      );
    }
  }

  Future<void> _preparePixelSampler(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 320,
      );
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() {
        _decodedImage = img;
        _rgbaBytes = byteData?.buffer.asUint8List();
      });
      // Auto-sample center color initially
      if (_aiResult?.boundingBox == null) {
        _sampleNormalized(const Offset(0.5, 0.5));
      }
    } catch (_) {}
  }

  void _sampleNormalized(Offset norm) {
    final img = _decodedImage;
    final bytes = _rgbaBytes;
    if (img == null || bytes == null) return;

    final cx = (norm.dx * img.width).round().clamp(0, img.width - 1);
    final cy = (norm.dy * img.height).round().clamp(0, img.height - 1);

    // Average a 5x5 patch to reduce camera sensor noise
    int rSum = 0, gSum = 0, bSum = 0, count = 0;
    for (int dy = -2; dy <= 2; dy++) {
      for (int dx = -2; dx <= 2; dx++) {
        final x = (cx + dx).clamp(0, img.width - 1);
        final y = (cy + dy).clamp(0, img.height - 1);
        final idx = (y * img.width + x) * 4;
        if (idx + 2 < bytes.length) {
          rSum += bytes[idx];
          gSum += bytes[idx + 1];
          bSum += bytes[idx + 2];
          count++;
        }
      }
    }
    if (count == 0) return;

    final sampled = Color.fromARGB(
      255,
      (rSum / count).round(),
      (gSum / count).round(),
      (bSum / count).round(),
    );
    final matched = PartRecognitionService.matchClosestColor(
      sampled,
      widget.repo.colors,
    );
    setState(() {
      _sampleNormPoint = norm;
      _sampledColor = matched;
    });
  }

  Future<void> _runVisualAi(File file) async {
    try {
      final result = await PartRecognitionService.predictPartType(file);
      if (!mounted) return;
      setState(() {
        _aiResult = result;
        _aiLoading = false;
      });
      if (result.boundingBox != null) {
        final r = result.boundingBox!.toNormalizedRect();
        _sampleNormalized(r.center);
      }
      final ids = result.items.take(6).map((e) => e.id).toList();
      if (ids.isNotEmpty) {
        await _resolveParts(ids);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiError = 'AI 视觉识别暂不可用（请检查网络），离线数字码识别不受影响';
        _aiLoading = false;
      });
    }
  }

  Future<void> _runOfflineOcr(File file) async {
    try {
      final result = await PartRecognitionService.recognizeTextOnDevice(
        file.path,
      );
      if (!mounted) return;
      setState(() {
        _ocrResult = result;
        _ocrLoading = false;
      });
      if (result.extractedCodes.isNotEmpty) {
        await _resolveParts(result.extractedCodes.take(8).toList());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocrError = '文字/数字码识别失败：$e';
        _ocrLoading = false;
      });
    }
  }

  Future<void> _resolveParts(List<String> ids) async {
    final found = await widget.repo.lookupBatch(ids);
    if (!mounted) return;
    setState(() {
      for (final p in found) {
        _matchedParts[p.legoId.toLowerCase()] = p;
        _matchedParts[p.gdsId.toUpperCase()] = p;
        for (final a in p.aliases) {
          _matchedParts[a.toLowerCase()] = p;
        }
      }
    });
  }

  BrickPart? _findMatched(String code) {
    return _matchedParts[code.toLowerCase()] ??
        _matchedParts[code.toUpperCase()];
  }

  void _openDetail(BrickPart part) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PartDetailScreen(part: part, repo: widget.repo),
      ),
    );
  }

  Future<void> _manualLookupCode(String code) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('正在查询 “$code” ...'),
        duration: const Duration(seconds: 2),
      ),
    );
    final found = await widget.repo.fetchOnlineAndCache(code);
    if (!mounted) return;
    if (found.isNotEmpty) {
      setState(() {
        for (final p in found) {
          _matchedParts[p.legoId.toLowerCase()] = p;
          _matchedParts[p.gdsId.toUpperCase()] = p;
        }
      });
      _openDetail(found.first);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('高德斯接口暂未找到 “$code”')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('拍照识砖与数字码'),
        actions: [
          if (_imageFile != null)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '重新识别',
              onPressed: () {
                final f = _imageFile;
                if (f == null) return;
                setState(() {
                  _aiLoading = true;
                  _ocrLoading = true;
                  _aiError = null;
                  _ocrError = null;
                });
                _runVisualAi(f);
                _runOfflineOcr(f);
              },
            ),
        ],
      ),
      body: _imageFile == null ? _buildEmptyState() : _buildResultView(),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.blueprintDark, AppColors.blueprintBlue],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFFFD86B).withValues(alpha: 0.7),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  size: 38,
                  color: Color(0xFFFFD86B),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '拍一张照，双引擎同时识别',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'AI 视觉识别零件种类与乐高/高德斯货号\n本地离线 OCR 识别积木底部的数字模具码与标签',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFD0E4F7),
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gobricksOrange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => _pickAndScan(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text(
                        '立即拍照',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => _pickAndScan(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded),
                      label: const Text(
                        '从相册选',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          '拍照小技巧',
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        const _TipCard(
          icon: Icons.category_rounded,
          color: AppColors.blueprintBlue,
          title: '识别零件种类',
          subtitle: '将单个积木放在浅色或纯色桌面上，斜上方拍摄轮廓最清晰。',
        ),
        const SizedBox(height: 8),
        const _TipCard(
          icon: Icons.pin_rounded,
          color: AppColors.gobricksOrange,
          title: '识别底部数字码',
          subtitle: '翻开积木底部，尽量避免塑料反光，拉近对准凹刻的 4~5 位数字号或包装袋 GDS 货号。',
        ),
        const SizedBox(height: 8),
        const _TipCard(
          icon: Icons.colorize_rounded,
          color: AppColors.successGreen,
          title: '点图识别色号',
          subtitle: '拍完照后可点击图片上积木任意位置，自动匹配最接近的高德斯/乐高色号。',
        ),
      ],
    );
  }

  Widget _buildResultView() {
    final file = _imageFile!;
    final aiItems = _aiResult?.items ?? const [];
    final ocrCodes = _ocrResult?.extractedCodes ?? const [];
    final rawText = _ocrResult?.rawText ?? '';

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Image preview with AI bounding box & tap-to-sample color
        Container(
          height: 280,
          decoration: BoxDecoration(
            color: const Color(0xFF0E1826),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                onTapDown: (details) {
                  final nx = (details.localPosition.dx / constraints.maxWidth)
                      .clamp(0.0, 1.0);
                  final ny = (details.localPosition.dy / constraints.maxHeight)
                      .clamp(0.0, 1.0);
                  _sampleNormalized(Offset(nx, ny));
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(file, fit: BoxFit.contain),
                    if (_aiResult?.boundingBox != null ||
                        _sampleNormPoint != null)
                      CustomPaint(
                        painter: _ScanOverlayPainter(
                          normBox: _aiResult?.boundingBox?.toNormalizedRect(),
                          samplePoint: _sampleNormPoint,
                        ),
                      ),
                    if (_sampledColor != null)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: _sampledColor!.solidColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${_sampledColor!.nameZh} · GDS ${_sampledColor!.gds}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 8,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.54),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '点击积木可重新取色匹配色号',
                          style: TextStyle(color: Colors.white70, fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _pickAndScan(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('重拍'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickAndScan(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('换张图'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Section 1: OCR Number Code Recognition
        _SectionHeader(
          icon: Icons.pin_rounded,
          title: '数字码识别（离线 OCR）',
          loading: _ocrLoading,
          color: AppColors.gobricksOrange,
        ),
        const SizedBox(height: 8),
        if (_ocrError != null)
          _StatusBanner(_ocrError!, isError: true)
        else if (!_ocrLoading && ocrCodes.isEmpty)
          _StatusBanner(
            rawText.isEmpty
                ? '未检测到清晰数字或编号（可翻至零件底部拉近重拍，或直接看下方 AI 视觉识别结果）'
                : '识别到文字但未匹配出标准编号，可展开下方原始文字查看。',
          )
        else if (ocrCodes.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ocrCodes.map((code) {
              final matched = _findMatched(code);
              return ActionChip(
                avatar: Icon(
                  matched != null
                      ? Icons.check_circle_rounded
                      : Icons.cloud_download_outlined,
                  size: 17,
                  color: matched != null
                      ? AppColors.successGreen
                      : AppColors.blueprintBlue,
                ),
                label: Text(
                  matched != null ? '$code → ${matched.gdsId}' : '查 $code',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () {
                  if (matched != null) {
                    _openDetail(matched);
                  } else {
                    _manualLookupCode(code);
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          ...ocrCodes
              .map((c) => _findMatched(c))
              .whereType<BrickPart>()
              .toSet()
              .map(
                (part) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PartListCard(
                    part: part,
                    previewColor: _sampledColor ??
                        widget.repo.colorByGds(part.defaultColorId),
                    isFavorite: widget.repo.isFavorite(part.gdsId),
                    onTap: () => _openDetail(part),
                    onToggleFavorite: () =>
                        widget.repo.toggleFavorite(part.gdsId),
                  ),
                ),
              ),
        ],
        if (rawText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Card(
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.text_snippet_outlined, size: 19),
                  title: const Text(
                    '识别到的全部原始文字',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        tooltip: '复制文字',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: rawText));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制识别文字')),
                          );
                        },
                      ),
                      Icon(
                        _showRawText
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                    ],
                  ),
                  onTap: () => setState(() => _showRawText = !_showRawText),
                ),
                if (_showRawText)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: SelectableText(
                      rawText,
                      style: const TextStyle(fontSize: 12, height: 1.45),
                    ),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 18),

        // Section 2: AI Visual Classification
        _SectionHeader(
          icon: Icons.auto_awesome_rounded,
          title: 'AI 零件种类与型号识别',
          loading: _aiLoading,
          color: AppColors.blueprintBlue,
        ),
        const SizedBox(height: 8),
        if (_aiError != null)
          _StatusBanner(_aiError!, isError: true)
        else if (!_aiLoading && aiItems.isEmpty)
          const _StatusBanner('未识别出明确的积木零件，请让积木居中、背景简洁后重试。')
        else
          ...aiItems.take(5).map((cand) {
            final matched = _findMatched(cand.id);
            final pct = (cand.score * 100).clamp(0, 100).round();
            final catZh = PartRecognitionService.translateCategory(
              cand.category,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (matched != null) {
                      _openDetail(matched);
                    } else {
                      _manualLookupCode(cand.id);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Row(
                      children: [
                        Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F8FB),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.lightBorder),
                          ),
                          child: cand.imgUrl.isNotEmpty
                              ? Image.network(
                                  cand.imgUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.extension_rounded,
                                    color: Colors.grey,
                                  ),
                                )
                              : const Icon(
                                  Icons.extension_rounded,
                                  color: Colors.grey,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      matched?.displayName ?? cand.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (pct >= 60
                                              ? AppColors.successGreen
                                              : AppColors.blueprintBlue)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$pct%',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: pct >= 60
                                            ? AppColors.successGreen
                                            : AppColors.blueprintBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '种类：$catZh${cand.category.isNotEmpty && catZh != cand.category ? " (${cand.category})" : ""}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.68),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _MiniBadge('乐高 #${cand.id}', const Color(0xFFB37E00)),
                                  if (matched != null)
                                    _MiniBadge(
                                      '高德斯 ${matched.gdsId}',
                                      AppColors.gobricksOrange,
                                    )
                                  else
                                    const _MiniBadge(
                                      '点击联网查高德斯号',
                                      AppColors.blueprintBlue,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool loading;
  final Color color;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.loading,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const Spacer(),
        if (loading)
          Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              ),
              const SizedBox(width: 6),
              Text(
                '识别中...',
                style: TextStyle(fontSize: 11.5, color: color),
              ),
            ],
          ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String text;
  final bool isError;

  const _StatusBanner(this.text, {this.isError = false});

  @override
  Widget build(BuildContext context) {
    final c = isError ? AppColors.gobricksOrange : AppColors.blueprintBlue;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12.5, color: c, height: 1.4),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _TipCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniBadge(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ScanOverlayPainter extends CustomPainter {
  final Rect? normBox;
  final Offset? samplePoint;

  const _ScanOverlayPainter({this.normBox, this.samplePoint});

  @override
  void paint(Canvas canvas, Size size) {
    if (normBox != null) {
      final rect = Rect.fromLTRB(
        normBox!.left * size.width,
        normBox!.top * size.height,
        normBox!.right * size.width,
        normBox!.bottom * size.height,
      );
      final paint = Paint()
        ..color = const Color(0xFFFFD86B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        paint,
      );
    }

    if (samplePoint != null) {
      final pt = Offset(
        samplePoint!.dx * size.width,
        samplePoint!.dy * size.height,
      );
      canvas.drawCircle(
        pt,
        8,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(
        pt,
        3,
        Paint()..color = AppColors.gobricksOrange,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScanOverlayPainter old) =>
      old.normBox != normBox || old.samplePoint != samplePoint;
}
