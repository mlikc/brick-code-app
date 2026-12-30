import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/brick_part.dart';
import 'gobricks_api.dart';

class BrickRepository extends ChangeNotifier {
  static const _favKey = 'fav_gds_ids';
  static const _historyKey = 'search_history';
  static const _cachedPartsKey = 'cached_online_parts';
  static const _blueprintsKey = 'saved_blueprints';
  static const _darkModeKey = 'dark_mode_pref';

  final List<BrickPart> _parts = [];
  final Map<String, BrickPart> _byGds = {};
  final Map<String, BrickPart> _byLego = {};
  final List<BrickColor> _colors = [];
  final List<String> _categories = [];
  final Set<String> _favorites = {};
  final List<String> _history = [];
  final List<SavedBlueprint> _blueprints = [];

  bool _loaded = false;
  bool _darkMode = false;

  bool get isLoaded => _loaded;
  bool get darkMode => _darkMode;
  List<BrickPart> get parts => List.unmodifiable(_parts);
  List<BrickColor> get colors => List.unmodifiable(_colors);
  List<String> get categories => List.unmodifiable(_categories);
  List<String> get history => List.unmodifiable(_history);
  List<SavedBlueprint> get blueprints => List.unmodifiable(_blueprints);
  Set<String> get favoriteIds => Set.unmodifiable(_favorites);

  List<BrickPart> get favoriteParts =>
      _parts.where((p) => _favorites.contains(p.gdsId)).toList();

  Future<void> init() async {
    if (_loaded) return;

    final partsRaw = await rootBundle.loadString('assets/data/parts.json');
    final colorsRaw = await rootBundle.loadString('assets/data/colors.json');

    final partsJson = jsonDecode(partsRaw) as List<dynamic>;
    final colorsJson = jsonDecode(colorsRaw) as List<dynamic>;

    _colors
      ..clear()
      ..addAll(
        colorsJson.map((e) => BrickColor.fromJson(e as Map<String, dynamic>)),
      );

    _parts.clear();
    _byGds.clear();
    _byLego.clear();

    for (final item in partsJson) {
      final part = BrickPart.fromJson(item as Map<String, dynamic>);
      _registerPart(part, atFront: false);
    }

    final prefs = await SharedPreferences.getInstance();
    _darkMode = prefs.getBool(_darkModeKey) ?? false;
    _favorites.addAll(prefs.getStringList(_favKey) ?? const []);
    _history.addAll(prefs.getStringList(_historyKey) ?? const []);

    final cachedRaw = prefs.getString(_cachedPartsKey);
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final cachedList = jsonDecode(cachedRaw) as List<dynamic>;
        for (final item in cachedList) {
          final p = BrickPart.fromJson(
            item as Map<String, dynamic>,
            isOnline: true,
          );
          if (!_byGds.containsKey(p.gdsId.toUpperCase())) {
            _registerPart(p, atFront: true);
          }
        }
      } catch (_) {}
    }

    final bpRaw = prefs.getString(_blueprintsKey);
    if (bpRaw != null && bpRaw.isNotEmpty) {
      try {
        final bpList = jsonDecode(bpRaw) as List<dynamic>;
        _blueprints
          ..clear()
          ..addAll(
            bpList.map(
              (e) => SavedBlueprint.fromJson(e as Map<String, dynamic>),
            ),
          );
      } catch (_) {}
    }

    _rebuildCategories();
    _loaded = true;
    notifyListeners();
  }

  void _registerPart(BrickPart part, {required bool atFront}) {
    if (_byGds.containsKey(part.gdsId.toUpperCase())) return;
    if (atFront) {
      _parts.insert(0, part);
    } else {
      _parts.add(part);
    }
    _byGds[part.gdsId.toUpperCase()] = part;
    _byLego[part.legoId.toLowerCase()] = part;
    for (final alias in part.aliases) {
      _byLego[alias.toLowerCase()] = part;
    }
  }

  void _rebuildCategories() {
    final counts = <String, int>{};
    for (final p in _parts) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    final sorted = counts.keys.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    _categories
      ..clear()
      ..addAll(sorted);
  }

  BrickColor colorByGds(String code) {
    final padded = code.padLeft(3, '0');
    return _colors.firstWhere(
      (c) => c.gds == padded || c.gds == code,
      orElse: () => _colors.firstWhere(
        (c) => c.gds == '080',
        orElse: () => _colors.first,
      ),
    );
  }

  List<BrickPart> searchLocal(String query, {String category = '全部'}) {
    final q = query.trim().toLowerCase();
    final qClean = q.replaceAll(RegExp(r'[\s\-_]'), '');

    Iterable<BrickPart> pool = _parts;
    if (category != '全部') {
      pool = pool.where((p) => p.category == category);
    }
    if (q.isEmpty) return pool.toList();

    final exact = <BrickPart>[];
    final prefix = <BrickPart>[];
    final partial = <BrickPart>[];

    for (final p in pool) {
      final legoLow = p.legoId.toLowerCase();
      final gdsLow = p.gdsId.toLowerCase();
      final gdsNoDash = gdsLow.replaceAll('-', '');
      final prodLow = p.productId.toLowerCase();
      final zhLow = p.nameZh.toLowerCase();
      final enLow = p.nameEn.toLowerCase();
      final aliasMatchExact = p.aliases.any((a) => a.toLowerCase() == q);
      final aliasMatchPartial = p.aliases.any((a) => a.toLowerCase().contains(q));

      if (legoLow == q ||
          gdsLow == q ||
          gdsNoDash == qClean ||
          (qClean.startsWith('gds') && gdsNoDash.startsWith(qClean) && gdsNoDash == qClean) ||
          aliasMatchExact) {
        exact.add(p);
      } else if (legoLow.startsWith(q) ||
          gdsLow.startsWith(q) ||
          gdsNoDash.startsWith(qClean) ||
          prodLow == q ||
          gdsNoDash == 'gds$qClean') {
        prefix.add(p);
      } else if (legoLow.contains(q) ||
          gdsLow.contains(q) ||
          gdsNoDash.contains(qClean) ||
          zhLow.contains(q) ||
          enLow.contains(q) ||
          p.category.toLowerCase().contains(q) ||
          aliasMatchPartial) {
        partial.add(p);
      }
    }

    return [...exact, ...prefix, ...partial];
  }

  /// Searches GoBricks live API and caches any newly discovered parts.
  Future<List<BrickPart>> fetchOnlineAndCache(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final candidates = <String>[trimmed];
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      candidates.add('GDS-$trimmed');
    }

    final found = await GoBricksApi.lookupIds(candidates);
    final newParts = <BrickPart>[];
    for (final part in found) {
      if (!_byGds.containsKey(part.gdsId.toUpperCase())) {
        _registerPart(part, atFront: true);
        newParts.add(part);
      }
    }

    if (newParts.isNotEmpty) {
      _rebuildCategories();
      await _persistCachedParts();
      notifyListeners();
    }
    return found;
  }

  Future<List<BrickPart>> lookupBatch(List<String> ids) async {
    final missing = <String>[];
    final result = <BrickPart>[];
    final seen = <String>{};

    for (final raw in ids) {
      final norm = GoBricksApi.normalizeQueryId(raw);
      if (norm.isEmpty) continue;
      final local = _byGds[norm.toUpperCase()] ?? _byLego[norm.toLowerCase()];
      if (local != null) {
        if (seen.add(local.gdsId)) result.add(local);
      } else {
        missing.add(norm);
      }
    }

    if (missing.isNotEmpty) {
      try {
        final online = await GoBricksApi.lookupIds(missing);
        var added = false;
        for (final p in online) {
          if (!_byGds.containsKey(p.gdsId.toUpperCase())) {
            _registerPart(p, atFront: true);
            added = true;
          }
          if (seen.add(p.gdsId)) result.add(p);
        }
        if (added) {
          _rebuildCategories();
          await _persistCachedParts();
          notifyListeners();
        }
      } catch (_) {}
    }
    return result;
  }

  Future<void> _persistCachedParts() async {
    final prefs = await SharedPreferences.getInstance();
    final onlineOnly = _parts.where((p) => p.isOnlineResult).toList();
    await prefs.setString(
      _cachedPartsKey,
      jsonEncode(onlineOnly.map((e) => e.toJson()).toList()),
    );
  }

  bool isFavorite(String gdsId) => _favorites.contains(gdsId);

  Future<void> toggleFavorite(String gdsId) async {
    if (_favorites.contains(gdsId)) {
      _favorites.remove(gdsId);
    } else {
      _favorites.add(gdsId);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, _favorites.toList());
  }

  Future<void> addHistory(String query) async {
    final q = query.trim();
    if (q.isEmpty || q.length > 32) return;
    _history.remove(q);
    _history.insert(0, q);
    if (_history.length > 12) {
      _history.removeRange(12, _history.length);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, _history);
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  Future<void> addBlueprint(SavedBlueprint bp) async {
    _blueprints.insert(0, bp);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _blueprintsKey,
      jsonEncode(_blueprints.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> removeBlueprint(String id) async {
    _blueprints.removeWhere((b) => b.id == id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _blueprintsKey,
      jsonEncode(_blueprints.map((e) => e.toJson()).toList()),
    );
  }

  List<SavedBlueprint> blueprintsForPart(BrickPart part) {
    final gds = part.gdsId.toUpperCase();
    final lego = part.legoId.toLowerCase();
    return _blueprints.where((b) {
      final link = b.linkedPartId.trim();
      return link.isNotEmpty &&
          (link.toUpperCase() == gds || link.toLowerCase() == lego);
    }).toList();
  }

  Future<void> toggleDarkMode() async {
    _darkMode = !_darkMode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, _darkMode);
  }
}
