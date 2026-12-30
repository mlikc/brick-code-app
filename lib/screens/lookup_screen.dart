import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../services/brick_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/part_card.dart';
import 'part_detail_screen.dart';
import 'photo_scan_screen.dart';

class LookupScreen extends StatefulWidget {
  final BrickRepository repo;

  const LookupScreen({super.key, required this.repo});

  @override
  State<LookupScreen> createState() => _LookupScreenState();
}

class _LookupScreenState extends State<LookupScreen> {
  final _controller = TextEditingController();
  String _selectedCategory = '全部';
  bool _isGrid = false;
  bool _isSearchingOnline = false;
  String? _onlineNotice;

  static const _hotQueries = [
    '3001',
    '3004',
    '3023',
    'GDS-542',
    'GDS-502',
    '光面板',
    '十字轴',
    '齿轮',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _performOnlineSearch() async {
    final q = _controller.text.trim();
    if (q.isEmpty || _isSearchingOnline) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSearchingOnline = true;
      _onlineNotice = null;
    });
    try {
      final found = await widget.repo.fetchOnlineAndCache(q);
      await widget.repo.addHistory(q);
      if (!mounted) return;
      if (found.isEmpty) {
        setState(() {
          _onlineNotice = '高德斯官方接口未找到 “$q” 对应的零件号';
        });
      } else {
        setState(() {
          _onlineNotice = '已在线查到 ${found.length} 个零件并缓存至本地';
        });
        if (found.length == 1) {
          _openDetail(found.first);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _onlineNotice = '联网查询失败，请检查网络后重试';
      });
    } finally {
      if (mounted) {
        setState(() => _isSearchingOnline = false);
      }
    }
  }

  void _applyQuery(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: q.length),
    );
    widget.repo.addHistory(q);
    setState(() {
      _selectedCategory = '全部';
      _onlineNotice = null;
    });
  }

  void _openDetail(BrickPart part) {
    if (_controller.text.trim().isNotEmpty) {
      widget.repo.addHistory(_controller.text.trim());
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PartDetailScreen(part: part, repo: widget.repo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repo,
      builder: (context, _) {
        final query = _controller.text.trim();
        final results = widget.repo.searchLocal(
          query,
          category: _selectedCategory,
        );
        final cats = ['全部', ...widget.repo.categories];

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.blueprintBlue, Color(0xFF1F78C8)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.extension_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 9),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('砖码通'),
                    Text(
                      '高德斯 · 乐高 零件对照与图纸助手',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF6B7C93),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => setState(() => _isGrid = !_isGrid),
                icon: Icon(
                  _isGrid ? Icons.view_list_rounded : Icons.grid_view_rounded,
                ),
                tooltip: _isGrid ? '切换列表视图' : '切换网格视图',
              ),
              IconButton(
                onPressed: widget.repo.toggleDarkMode,
                icon: Icon(
                  widget.repo.darkMode
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                ),
                tooltip: '切换深浅色主题',
              ),
            ],
          ),
          body: Column(
            children: [
              // Search Header
              Container(
                color: Theme.of(context).appBarTheme.backgroundColor,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() => _onlineNotice = null),
                      onSubmitted: (val) {
                        if (val.trim().isEmpty) return;
                        widget.repo.addHistory(val);
                        if (results.isEmpty) {
                          _performOnlineSearch();
                        }
                      },
                      decoration: InputDecoration(
                        hintText: '输入乐高号 (3001)、高德斯号 (GDS-542) 或名称',
                        hintStyle: const TextStyle(fontSize: 13.5),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (query.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 19),
                                onPressed: () {
                                  _controller.clear();
                                  setState(() => _onlineNotice = null);
                                },
                              ),
                            if (query.isEmpty)
                              IconButton(
                                icon: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 21,
                                ),
                                tooltip: '拍照识砖 / 数字码',
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          PhotoScanScreen(repo: widget.repo),
                                    ),
                                  );
                                },
                              ),
                            if (query.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: _isSearchingOnline
                                      ? null
                                      : _performOnlineSearch,
                                  child: _isSearchingOnline
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text(
                                          '联网查',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (query.isEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 30,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            if (widget.repo.history.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.only(right: 6, top: 6),
                                child: Icon(
                                  Icons.history_rounded,
                                  size: 15,
                                  color: Colors.grey,
                                ),
                              ),
                              ...widget.repo.history.take(5).map(
                                    (h) => Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ActionChip(
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        label: Text(
                                          h,
                                          style: const TextStyle(fontSize: 11.5),
                                        ),
                                        onPressed: () => _applyQuery(h),
                                      ),
                                    ),
                                  ),
                            ] else
                              ..._hotQueries.map(
                                (h) => Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    label: Text(
                                      h,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    onPressed: () => _applyQuery(h),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Category filter strip
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: cats.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final cat = cats[index];
                    final selected = cat == _selectedCategory;
                    return FilterChip(
                      selected: selected,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              // Count / status strip
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                child: Row(
                  children: [
                    Text(
                      query.isEmpty
                          ? '离线库已收录 ${results.length} 款零件'
                          : '匹配 ${results.length} 款零件',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.62),
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      '支持离线秒查 · 联网补全',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.blueprintBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_onlineNotice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blueprintBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _onlineNotice!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.blueprintBlue,
                      ),
                    ),
                  ),
                ),
              // Results list/grid
              Expanded(
                child: results.isEmpty
                    ? _EmptySearchView(
                        query: query,
                        isSearching: _isSearchingOnline,
                        onOnlineSearch: _performOnlineSearch,
                      )
                    : _isGrid
                    ? GridView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 20),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.84,
                            ),
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final part = results[index];
                          return PartGridCard(
                            part: part,
                            previewColor: widget.repo.colorByGds(
                              part.defaultColorId,
                            ),
                            isFavorite: widget.repo.isFavorite(part.gdsId),
                            onTap: () => _openDetail(part),
                            onToggleFavorite: () =>
                                widget.repo.toggleFavorite(part.gdsId),
                          );
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 20),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final part = results[index];
                          return PartListCard(
                            part: part,
                            previewColor: widget.repo.colorByGds(
                              part.defaultColorId,
                            ),
                            isFavorite: widget.repo.isFavorite(part.gdsId),
                            onTap: () => _openDetail(part),
                            onToggleFavorite: () =>
                                widget.repo.toggleFavorite(part.gdsId),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptySearchView extends StatelessWidget {
  final String query;
  final bool isSearching;
  final VoidCallback onOnlineSearch;

  const _EmptySearchView({
    required this.query,
    required this.isSearching,
    required this.onOnlineSearch,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.manage_search_rounded,
              size: 56,
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              '离线库暂未找到 “$query”',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '你可以尝试联网查询高德斯官方接口，\n自动获取对应的乐高号、高德斯号和零件图片。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: isSearching ? null : onOnlineSearch,
              icon: isSearching
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_download_rounded),
              label: Text(isSearching ? '正在联网检索...' : '联网查询高德斯数据库'),
            ),
          ],
        ),
      ),
    );
  }
}
