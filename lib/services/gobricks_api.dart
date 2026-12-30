import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/brick_part.dart';

class GoBricksApi {
  static const _endpoint =
      'https://gobricks.cn/frontend/v1/community/lego2ItemList';

  /// Look up one or more IDs (supports both LEGO Design IDs like "3001"
  /// and GoBricks IDs like "GDS-542" or "GDS-542-080").
  static Future<List<BrickPart>> lookupIds(
    List<String> rawIds, {
    String ldrColorId = '0',
  }) async {
    final cleanedIds = <String>[];
    final seen = <String>{};
    for (final raw in rawIds) {
      final normalized = normalizeQueryId(raw);
      if (normalized.isNotEmpty && seen.add(normalized)) {
        cleanedIds.add(normalized);
      }
    }
    if (cleanedIds.isEmpty) return [];

    final payload = {
      'testList': cleanedIds
          .map(
            (id) => {
              'color_type': 'ldr',
              'colorid': ldrColorId,
              'designid': id,
              'quantity': 1,
            },
          )
          .toList(),
    };

    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: const {
            'Content-Type': 'application/json',
            'Referer': 'https://gobricks.cn/',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      throw Exception('高德斯接口返回异常 (${response.statusCode})');
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final results = <String, BrickPart>{};

    for (final key in [
      'itemList',
      'colorDeficiency',
      'inventoryDeficiency',
      'noSellList',
    ]) {
      final list = data[key];
      if (list is! List) continue;
      for (final entry in list) {
        if (entry is! Map<String, dynamic>) continue;
        final info = entry['info'];
        if (info is! Map<String, dynamic>) continue;
        final part = _parseInfo(entry, info);
        if (part != null) {
          results[part.gdsId] = part;
        }
      }
    }

    return results.values.toList();
  }

  /// Normalizes user input such as "gds542", "GDS-542-080", " 3001 " -> "GDS-542" or "3001".
  static String normalizeQueryId(String raw) {
    final s = raw.trim().toUpperCase();
    if (s.isEmpty) return '';
    final gdsMatch = RegExp(r'^GDS[-\s]?(\d+)(?:[-\s]\d+)?$').firstMatch(s);
    if (gdsMatch != null) {
      return 'GDS-${gdsMatch.group(1)}';
    }
    return raw.trim();
  }

  static BrickPart? _parseInfo(
    Map<String, dynamic> entry,
    Map<String, dynamic> info,
  ) {
    final productId = (info['product_id'] ?? '').toString().trim();
    if (productId.isEmpty) return null;

    final rawDesignId = (info['designid'] ?? entry['designid'] ?? '')
        .toString()
        .trim();
    final rawItemId = (info['id'] ?? entry['item_id'] ?? 'GDS-$productId')
        .toString()
        .trim();
    final gdsMatch = RegExp(r'(GDS-\d+)', caseSensitive: false).firstMatch(rawItemId);
    final gdsId = gdsMatch != null ? gdsMatch.group(1)!.toUpperCase() : 'GDS-$productId';
    final colorId = (info['color_id'] ?? '080').toString().trim().padLeft(3, '0');
    final caption = (info['caption'] ?? info['info_text'] ?? '').toString().trim();
    final captionEn = (info['caption_en'] ?? '').toString().trim();
    final picture = (info['picture'] ??
            'https://image.gobricks.cn/newproducts/$colorId/$productId.png')
        .toString()
        .trim();

    return BrickPart(
      legoId: rawDesignId,
      gdsId: gdsId,
      productId: productId,
      nameZh: caption.isNotEmpty ? caption : (captionEn.isNotEmpty ? captionEn : rawDesignId),
      nameEn: captionEn,
      category: (info['ldd_catalog'] ?? '其他').toString().trim().isEmpty
          ? '其他'
          : (info['ldd_catalog'] ?? '其他').toString().trim(),
      lddCode: (info['ldd_code'] ?? '').toString().trim(),
      price: double.tryParse('${info['eshop_price'] ?? info['price'] ?? 0}') ?? 0,
      weight: double.tryParse('${info['product_weight'] ?? 0}') ?? 0,
      defaultColorId: colorId,
      imageUrl: picture,
      inventory: int.tryParse('${info['inventory'] ?? 0}') ?? 0,
      shelfState: (info['shelf_state'] ?? 'ON_SHELF').toString(),
      isOnlineResult: true,
    );
  }
}
