import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../services/brick_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/part_card.dart';
import 'part_detail_screen.dart';

class ColorsScreen extends StatefulWidget {
  final BrickRepository repo;

  const ColorsScreen({super.key, required this.repo});

  @override
  State<ColorsScreen> createState() => _ColorsScreenState();
}

class _ColorsScreenState extends State<ColorsScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedGroup = '全部';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已复制色号：$text'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = [
      '全部',
      '中性色',
      '红粉系',
      '橙黄系',
      '绿色系',
      '蓝色系',
      '紫色系',
      '棕褐系',
      '透明色',
    ];
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = widget.repo.colors.where((c) {
      if (_selectedGroup != '全部' && c.group != _selectedGroup) return false;
      if (q.isEmpty) return true;
      return c.nameZh.toLowerCase().contains(q) ||
          c.nameEn.toLowerCase().contains(q) ||
          c.lddName.toLowerCase().contains(q) ||
          c.gds.toLowerCase().contains(q) ||
          c.lego.toLowerCase().contains(q) ||
          c.bl.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('色号对照表（54 色）'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: '搜索颜色名、高德斯色号(080)、乐高色号(26)或BL色号',
                hintStyle: const TextStyle(fontSize: 13),
                prefixIcon: const Icon(Icons.palette_outlined),
                suffixIcon: q.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              itemCount: groups.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final g = groups[index];
                final sel = g == _selectedGroup;
                return FilterChip(
                  label: Text(g, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedGroup = g),
                );
              },
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final c = filtered[index];
                return Card(
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.color,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: c.needsDarkBorder
                              ? Colors.grey.shade400
                              : Colors.black12,
                        ),
                      ),
                      child: c.isTrans
                          ? const Icon(
                              Icons.blur_on_rounded,
                              size: 18,
                              color: Colors.black54,
                            )
                          : null,
                    ),
                    title: Text(
                      '${c.nameZh}  ·  ${c.nameEn}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _MiniTag('GDS ${c.gds}', AppColors.gobricksOrange),
                          _MiniTag(
                            'LEGO ${c.lego.isEmpty ? "-" : c.lego}',
                            const Color(0xFFB37E00),
                          ),
                          _MiniTag(
                            'BL ${c.bl.isEmpty ? "-" : c.bl}',
                            AppColors.blueprintBlue,
                          ),
                          _MiniTag('LDR ${c.ldr}', Colors.blueGrey),
                        ],
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      tooltip: '复制色号',
                      onPressed: () =>
                          _copy('${c.nameZh} GDS:${c.gds} LEGO:${c.lego} BL:${c.bl}'),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class FavoritesAndBomScreen extends StatefulWidget {
  final BrickRepository repo;

  const FavoritesAndBomScreen({super.key, required this.repo});

  @override
  State<FavoritesAndBomScreen> createState() => _FavoritesAndBomScreenState();
}

class _FavoritesAndBomScreenState extends State<FavoritesAndBomScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _bomInputCtrl = TextEditingController(
    text: '3001, 4\n3004, 6\n3023, 8\nGDS-509, 2',
  );
  bool _converting = false;
  List<_BomResult> _bomResults = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _bomInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _convertBom() async {
    final lines = _bomInputCtrl.text
        .split(RegExp(r'[\r\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (lines.isEmpty) return;

    final entries = <String, int>{};
    final order = <String>[];
    for (final line in lines) {
      final parts = line.split(RegExp(r'[,，\s\t]+'));
      final id = parts.first.trim();
      final qty =
          parts.length > 1 ? (int.tryParse(parts[1].trim()) ?? 1) : 1;
      if (id.isEmpty) continue;
      if (!entries.containsKey(id)) order.add(id);
      entries[id] = (entries[id] ?? 0) + qty.clamp(1, 9999);
    }

    setState(() => _converting = true);
    try {
      final found = await widget.repo.lookupBatch(order);
      final byId = <String, BrickPart>{};
      for (final p in found) {
        byId[p.gdsId.toUpperCase()] = p;
        byId[p.legoId.toLowerCase()] = p;
        for (final a in p.aliases) {
          byId[a.toLowerCase()] = p;
        }
      }
      final list = <_BomResult>[];
      for (final rawId in order) {
        final normGds = rawId.toUpperCase().replaceAll(RegExp(r'\s+'), '');
        final key = byId[normGds] ??
            byId[rawId.toLowerCase()] ??
            (RegExp(r'^GDS\d+$', caseSensitive: false).hasMatch(normGds)
                ? byId[normGds.replaceFirst(RegExp(r'^GDS', caseSensitive: false), 'GDS-')]
                : null);
        list.add(_BomResult(inputId: rawId, qty: entries[rawId]!, part: key));
      }
      if (!mounted) return;
      setState(() => _bomResults = list);
    } finally {
      if (mounted) setState(() => _converting = false);
    }
  }

  void _copyCsv(List<_BomResult> rows) {
    final buf = StringBuffer('输入编号,数量,高德斯货号,乐高设计号,中文名称,参考单价,小计\n');
    for (final r in rows) {
      final p = r.part;
      if (p != null) {
        buf.writeln(
          '${r.inputId},${r.qty},${p.gdsId},${p.legoId},"${p.displayName}",${p.price.toStringAsFixed(2)},${(p.price * r.qty).toStringAsFixed(2)}',
        );
      } else {
        buf.writeln('${r.inputId},${r.qty},未匹配,,,,');
      }
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已复制对照 CSV 清单到剪贴板')),
    );
  }

  void _copyFavoritesCsv(List<BrickPart> favs) {
    final buf = StringBuffer('高德斯货号,乐高设计号,中文名称,英文名称,分类,参考单价,克重(g)\n');
    for (final p in favs) {
      buf.writeln(
        '${p.gdsId},${p.legoId},"${p.displayName}","${p.nameEn}",${p.category},${p.price.toStringAsFixed(2)},${p.weight.toStringAsFixed(3)}',
      );
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已导出 ${favs.length} 条收藏零件为 CSV')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('收藏与批量转换'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.swap_horiz_rounded, size: 19), text: '批量对照'),
            Tab(icon: Icon(Icons.star_rounded, size: 19), text: '我的收藏'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildBomTab(),
          _buildFavTab(),
        ],
      ),
    );
  }

  Widget _buildBomTab() {
    final totalPrice = _bomResults.fold<double>(
      0,
      (sum, r) => sum + (r.part?.price ?? 0) * r.qty,
    );
    final totalCount = _bomResults.fold<int>(0, (sum, r) => sum + r.qty);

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
                  '粘贴零件编号批量互转',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '每行一个，支持“编号, 数量”格式，自动识别乐高号与高德斯号（缺失自动联网查）',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.62),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bomInputCtrl,
                  maxLines: 5,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: '3001, 4\n3004, 6\nGDS-502, 2',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _converting ? null : _convertBom,
                        icon: _converting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.sync_alt_rounded),
                        label: Text(_converting ? '正在匹配...' : '开始批量对照'),
                      ),
                    ),
                    if (_bomResults.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _copyCsv(_bomResults),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('复制 CSV'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_bomResults.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.blueprintBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '共 ${_bomResults.length} 种 / $totalCount 件',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.blueprintBlue,
                  ),
                ),
                Text(
                  '参考总价 ¥${totalPrice.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.gobricksOrange,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ..._bomResults.map((r) {
            final p = r.part;
            if (p == null) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.help_outline_rounded,
                      color: Colors.grey,
                    ),
                    title: Text('${r.inputId}  (×${r.qty})'),
                    subtitle: const Text('未在离线库或高德斯接口匹配到'),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(
                    '${p.displayName}  ×${r.qty}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text('${p.gdsId}  ⇄  LEGO ${p.legoId}'),
                  trailing: Text(
                    '¥${(p.price * r.qty).toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.gobricksOrange,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PartDetailScreen(part: p, repo: widget.repo),
                      ),
                    );
                  },
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildFavTab() {
    return ListenableBuilder(
      listenable: widget.repo,
      builder: (context, _) {
        final favs = widget.repo.favoriteParts;
        if (favs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star_border_rounded,
                  size: 56,
                  color: Colors.grey.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 10),
                const Text(
                  '还没有收藏常用零件',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '在搜索结果或详情页点击星标即可收藏，支持一键导出 CSV',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  Text(
                    '已收藏 ${favs.length} 款零件',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _copyFavoritesCsv(favs),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('复制 CSV'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                itemCount: favs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final part = favs[index];
                  return PartListCard(
                    part: part,
                    previewColor: widget.repo.colorByGds(part.defaultColorId),
                    isFavorite: true,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              PartDetailScreen(part: part, repo: widget.repo),
                        ),
                      );
                    },
                    onToggleFavorite: () =>
                        widget.repo.toggleFavorite(part.gdsId),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BomResult {
  final String inputId;
  final int qty;
  final BrickPart? part;

  const _BomResult({
    required this.inputId,
    required this.qty,
    required this.part,
  });
}

class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniTag(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
