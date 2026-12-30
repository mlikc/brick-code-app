import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../services/pdf_renderer_service.dart';
import '../theme/app_theme.dart';

class BlueprintViewerScreen extends StatefulWidget {
  final SavedBlueprint bp;

  const BlueprintViewerScreen({super.key, required this.bp});

  @override
  State<BlueprintViewerScreen> createState() => _BlueprintViewerScreenState();
}

class _BlueprintViewerScreenState extends State<BlueprintViewerScreen> {
  int _pageCount = 0;
  int _currentPage = 0;
  Uint8List? _pageBytes;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.bp.isPdf) {
      _initPdf();
    } else {
      _loading = false;
    }
  }

  Future<void> _initPdf() async {
    if (!PdfRendererService.isSupported) {
      setState(() {
        _loading = false;
        _error = '当前平台不支持内置 PDF 渲染，请在安卓设备上打开查看。';
      });
      return;
    }
    try {
      final count = await PdfRendererService.getPageCount(widget.bp.filePath);
      if (count <= 0) {
        setState(() {
          _loading = false;
          _error = '未能读取到 PDF 页面，文件可能已损坏或加密。';
        });
        return;
      }
      _pageCount = count;
      await _renderPage(0);
    } catch (e) {
      setState(() {
        _loading = false;
        _error = '打开 PDF 失败：$e';
      });
    }
  }

  Future<void> _renderPage(int index) async {
    setState(() {
      _loading = true;
      _error = null;
      _currentPage = index;
    });
    try {
      final bytes = await PdfRendererService.renderPage(
        widget.bp.filePath,
        index,
        width: 1440,
      );
      if (!mounted) return;
      setState(() {
        _pageBytes = bytes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '渲染第 ${index + 1} 页失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1520),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121E2D),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.bp.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: Colors.white),
            ),
            if (widget.bp.isPdf && _pageCount > 0)
              Text(
                '第 ${_currentPage + 1} / $_pageCount 页',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: _buildBody(),
      bottomNavigationBar: widget.bp.isPdf && _pageCount > 1
          ? SafeArea(
              child: Container(
                color: const Color(0xFF121E2D),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _currentPage > 0 && !_loading
                          ? () => _renderPage(_currentPage - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('上一页'),
                    ),
                    Text(
                      '${_currentPage + 1} / $_pageCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _currentPage < _pageCount - 1 && !_loading
                          ? () => _renderPage(_currentPage + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('下一页'),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.blueprintBlue),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ),
      );
    }
    if (widget.bp.isPdf) {
      if (_pageBytes == null) {
        return const Center(
          child: Text('无可用页面图像', style: TextStyle(color: Colors.white70)),
        );
      }
      return InteractiveViewer(
        minScale: 0.7,
        maxScale: 5.0,
        child: Center(
          child: Image.memory(_pageBytes!, fit: BoxFit.contain),
        ),
      );
    }

    final file = File(widget.bp.filePath);
    if (!kIsWeb && !file.existsSync()) {
      return const Center(
        child: Text('本地图纸文件已被移动或删除', style: TextStyle(color: Colors.white70)),
      );
    }
    return InteractiveViewer(
      minScale: 0.6,
      maxScale: 5.0,
      child: Center(
        child: Image.file(file, fit: BoxFit.contain),
      ),
    );
  }
}
