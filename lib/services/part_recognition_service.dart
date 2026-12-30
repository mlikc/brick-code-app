import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import 'gobricks_api.dart';

class BrickognizeBoundingBox {
  final double left;
  final double upper;
  final double right;
  final double lower;
  final double imageWidth;
  final double imageHeight;
  final double score;

  const BrickognizeBoundingBox({
    required this.left,
    required this.upper,
    required this.right,
    required this.lower,
    required this.imageWidth,
    required this.imageHeight,
    required this.score,
  });

  factory BrickognizeBoundingBox.fromJson(Map<String, dynamic> json) {
    double toD(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return BrickognizeBoundingBox(
      left: toD(json['left']),
      upper: toD(json['upper']),
      right: toD(json['right']),
      lower: toD(json['lower']),
      imageWidth: math.max(toD(json['image_width']), 1),
      imageHeight: math.max(toD(json['image_height']), 1),
      score: toD(json['score']),
    );
  }

  Rect toNormalizedRect() => Rect.fromLTRB(
    (left / imageWidth).clamp(0.0, 1.0),
    (upper / imageHeight).clamp(0.0, 1.0),
    (right / imageWidth).clamp(0.0, 1.0),
    (lower / imageHeight).clamp(0.0, 1.0),
  );
}

class BrickognizeCandidate {
  final String id; // LEGO / BrickLink Design ID, e.g. "3001"
  final String name;
  final String category;
  final String imgUrl;
  final double score;

  const BrickognizeCandidate({
    required this.id,
    required this.name,
    required this.category,
    required this.imgUrl,
    required this.score,
  });

  factory BrickognizeCandidate.fromJson(Map<String, dynamic> json) {
    final s = json['score'];
    return BrickognizeCandidate(
      id: (json['id'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      category: (json['category'] ?? '').toString().trim(),
      imgUrl: (json['img_url'] ?? '').toString().trim(),
      score: s is num ? s.toDouble() : double.tryParse('$s') ?? 0,
    );
  }
}

class BrickognizeResult {
  final BrickognizeBoundingBox? boundingBox;
  final List<BrickognizeCandidate> items;

  const BrickognizeResult({this.boundingBox, required this.items});
}

class OcrResult {
  final String rawText;
  final List<String> extractedCodes;

  const OcrResult({required this.rawText, required this.extractedCodes});
}

class PartRecognitionService {
  static const _predictEndpoint = 'https://api.brickognize.com/predict/parts/';

  /// Calls Brickognize free visual AI endpoint to classify a brick photo
  /// into LEGO / BrickLink Design IDs and categories.
  static Future<BrickognizeResult> predictPartType(File imageFile) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(_predictEndpoint),
    );
    request.files.add(
      await http.MultipartFile.fromPath('query_image', imageFile.path),
    );

    final streamed = await request.send().timeout(const Duration(seconds: 20));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode != 200) {
      throw Exception('AI 识砖接口返回异常 (${streamed.statusCode})');
    }

    final json = jsonDecode(body) as Map<String, dynamic>;
    final bboxRaw = json['bounding_box'];
    final bbox = bboxRaw is Map<String, dynamic>
        ? BrickognizeBoundingBox.fromJson(bboxRaw)
        : null;

    final itemsRaw = json['items'];
    final items = <BrickognizeCandidate>[];
    if (itemsRaw is List) {
      for (final entry in itemsRaw) {
        if (entry is Map<String, dynamic>) {
          final cand = BrickognizeCandidate.fromJson(entry);
          if (cand.id.isNotEmpty) {
            items.add(cand);
          }
        }
      }
    }

    return BrickognizeResult(boundingBox: bbox, items: items);
  }

  /// Runs on-device ML Kit OCR to read printed or embossed numbers/codes.
  static Future<OcrResult> recognizeTextOnDevice(String imagePath) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const OcrResult(rawText: '', extractedCodes: []);
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);
      final rawText = recognized.text.trim();
      final codes = extractPartCodes(rawText);
      return OcrResult(rawText: rawText, extractedCodes: codes);
    } finally {
      await recognizer.close();
    }
  }

  /// Extracts candidate GoBricks (GDS-xxx) and LEGO (4-6 digit) part codes
  /// from OCR text, including gentle normalization for embossed-plastic typos.
  static List<String> extractPartCodes(String rawText) {
    if (rawText.trim().isEmpty) return [];

    final codes = <String>[];
    final seen = <String>{};

    void addCode(String code) {
      final norm = GoBricksApi.normalizeQueryId(code);
      if (norm.isNotEmpty && seen.add(norm.toUpperCase())) {
        codes.add(norm);
      }
    }

    // 1. Explicit GDS codes: GDS-542, GDS 542, GDS-542-080, GDS542
    final gdsRegex = RegExp(
      r'\bG\s*D\s*S[-\s]?([0-9OIlS]{2,5})(?:[-\s]\d{2,3})?\b',
      caseSensitive: false,
    );
    for (final m in gdsRegex.allMatches(rawText)) {
      final digits = _fixEmbossedDigits(m.group(1)!);
      if (RegExp(r'^\d{2,5}$').hasMatch(digits)) {
        addCode('GDS-$digits');
      }
    }

    // 2. Classic LEGO Design IDs: 4-6 digits optionally followed by mold letter (e.g. 3069b)
    final legoRegex = RegExp(r'\b(\d{4,6}[a-zA-Z]?)\b');
    for (final m in legoRegex.allMatches(rawText)) {
      final token = m.group(1)!;
      // Skip common years if clearly standalone? Keep most 4-digit codes since 3001/2780/4070 are bricks!
      addCode(token);
    }

    // 3. Soft recovery for embossed tokens with 1-2 OCR digit confusions (e.g. "3OO1", "3O23b")
    final softRegex = RegExp(r'\b([0-9OIlS]{4,5}[a-zA-Z]?)\b');
    for (final m in softRegex.allMatches(rawText)) {
      final raw = m.group(1)!;
      final suffix = RegExp(r'[a-zA-Z]$').hasMatch(raw)
          ? raw.substring(raw.length - 1).toLowerCase()
          : '';
      final head = suffix.isEmpty ? raw : raw.substring(0, raw.length - 1);
      final fixedHead = _fixEmbossedDigits(head);
      // Only accept if at least 2 original chars were already real digits
      final realDigits = RegExp(r'\d').allMatches(head).length;
      if (realDigits >= 2 && RegExp(r'^\d{4,5}$').hasMatch(fixedHead)) {
        // Avoid trailing garbage letters other than common mold suffixes a-e
        if (suffix.isEmpty || 'abcde'.contains(suffix)) {
          addCode('$fixedHead$suffix');
        }
      }
    }

    return codes;
  }

  static String _fixEmbossedDigits(String s) {
    return s
        .replaceAll('O', '0')
        .replaceAll('o', '0')
        .replaceAll('I', '1')
        .replaceAll('l', '1')
        .replaceAll('S', '5')
        .replaceAll('s', '5');
  }

  /// Translates common Brickognize English categories to Chinese labels.
  static String translateCategory(String english) {
    final e = english.trim().toLowerCase();
    const map = {
      'brick': '基础砖',
      'brick, modified': '异形砖',
      'brick, round': '圆形砖',
      'plate': '基础板',
      'plate, modified': '异形板',
      'plate, round': '圆形板',
      'tile': '光面板',
      'tile, modified': '异形光面板',
      'tile, round': '圆形光面板',
      'slope': '坡面砖',
      'slope, curved': '弧面坡砖',
      'slope, inverted': '反坡砖',
      'wedge': '楔形砖',
      'wedge, plate': '楔形板',
      'arch': '拱形砖',
      'technic, brick': '科技砖',
      'technic, liftarm': '孔臂梁',
      'technic, axle': '十字轴',
      'technic, gear': '齿轮',
      'technic, pin': '插栓',
      'technic, connector': '轴栓连接件',
      'wheel': '车轮/轮毂',
      'tire & tread': '轮胎',
      'window': '窗户',
      'door': '门',
      'hinge': '铰链',
      'bracket': '托架件',
      'panel': '挡板/面板',
      'plant': '植物/饰物',
      'minifigure': '人仔配件',
    };
    return map[e] ?? english;
  }

  /// Matches a sampled RGB color to the closest opaque GoBricks/LEGO color.
  static BrickColor matchClosestColor(Color sampled, List<BrickColor> palette) {
    final candidates = palette.where((c) => !c.isTrans && c.gds != 'xxx').toList();
    if (candidates.isEmpty) return palette.first;

    final sr = (sampled.r * 255.0).round();
    final sg = (sampled.g * 255.0).round();
    final sb = (sampled.b * 255.0).round();

    BrickColor best = candidates.first;
    double bestDist = double.infinity;
    for (final c in candidates) {
      final sc = c.solidColor;
      final r = (sc.r * 255.0).round();
      final g = (sc.g * 255.0).round();
      final b = (sc.b * 255.0).round();
      // Weighted perceptual RGB distance (redmean approximation)
      final rMean = (sr + r) / 2.0;
      final dr = sr - r;
      final dg = sg - g;
      final db = sb - b;
      final dist = (2 + rMean / 256.0) * dr * dr +
          4 * dg * dg +
          (2 + (255 - rMean) / 256.0) * db * db;
      if (dist < bestDist) {
        bestDist = dist;
        best = c;
      }
    }
    return best;
  }
}
