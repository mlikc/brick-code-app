import 'brick_part.dart';

enum PartShapeKind {
  brick,
  plate,
  tile,
  roundBrick,
  roundPlate,
  slope,
  arch,
  technicBrick,
  technicBeam,
  axle,
  gear,
  wheel,
  windowOrDoor,
  generic,
}

/// Real LEGO/GoBricks metric constants:
/// - 1 stud pitch = 8.0 mm = 20 LDU
/// - 1 plate height = 3.2 mm = 8 LDU
/// - 1 brick height = 9.6 mm = 24 LDU (3 plates)
/// - Stud diameter = 4.8 mm, Stud height = 1.7 mm
class PartGeometry {
  final PartShapeKind kind;
  final int widthStuds; // X axis
  final int lengthStuds; // Z axis
  final int heightPlates; // Y axis (3 plates = 1 brick)
  final bool hasTopStuds;
  final int axleLength;
  final int gearTeeth;
  final int holesCount;

  const PartGeometry({
    required this.kind,
    required this.widthStuds,
    required this.lengthStuds,
    required this.heightPlates,
    this.hasTopStuds = true,
    this.axleLength = 0,
    this.gearTeeth = 0,
    this.holesCount = 0,
  });

  double get widthMm => (widthStuds * 80) / 10.0;
  double get lengthMm => (lengthStuds * 80) / 10.0;
  double get heightMm => (heightPlates * 32) / 10.0;

  int get widthLdu => widthStuds * 20;
  int get lengthLdu => lengthStuds * 20;
  int get heightLdu => heightPlates * 8;

  String get shapeLabel {
    switch (kind) {
      case PartShapeKind.brick:
        return '基础砖体';
      case PartShapeKind.plate:
        return '基础薄板';
      case PartShapeKind.tile:
        return '光面无凸点板';
      case PartShapeKind.roundBrick:
        return '圆柱砖体';
      case PartShapeKind.roundPlate:
        return '圆形薄板';
      case PartShapeKind.slope:
        return '斜面坡砖';
      case PartShapeKind.arch:
        return '拱形桥砖';
      case PartShapeKind.technicBrick:
        return '科技带孔砖';
      case PartShapeKind.technicBeam:
        return '科技孔臂梁';
      case PartShapeKind.axle:
        return '十字传动轴';
      case PartShapeKind.gear:
        return '精密传动齿轮';
      case PartShapeKind.wheel:
        return '轮毂/轮胎组件';
      case PartShapeKind.windowOrDoor:
        return '门窗框架件';
      case PartShapeKind.generic:
        return '异形/特殊结构件';
    }
  }

  String get dimensionSummary {
    if (kind == PartShapeKind.axle) {
      return '${axleLength}L (${(axleLength * 8.0).toStringAsFixed(1)} mm)';
    }
    if (kind == PartShapeKind.gear) {
      return '$gearTeeth齿 Ø${(gearTeeth * 1.6 + 2.0).toStringAsFixed(1)} mm';
    }
    return '$widthStuds×$lengthStuds×${heightPlates == 3 ? "1砖" : heightPlates % 3 == 0 ? "${heightPlates ~/ 3}砖" : "$heightPlates板"}';
  }

  static PartGeometry fromPart(BrickPart part) {
    final text = '${part.nameZh} ${part.nameEn}'.toLowerCase();
    final cat = part.category;

    // Extract WxL pattern like 2x4, 1 x 2, 2×6
    final dimRegex = RegExp(r'(\d+)\s*[x×]\s*(\d+)');
    final dimMatch = dimRegex.firstMatch(text);
    int w = 2;
    int l = 2;
    if (dimMatch != null) {
      final a = int.tryParse(dimMatch.group(1)!) ?? 2;
      final b = int.tryParse(dimMatch.group(2)!) ?? 2;
      w = (a <= b ? a : b).clamp(1, 16);
      l = (a <= b ? b : a).clamp(1, 16);
    }

    // Determine shape kind & height
    if (text.contains('十字轴') || (text.contains('axle') && !text.contains('pin') && !text.contains('connector') && !text.contains('连接'))) {
      final lenMatch = RegExp(r'(\d+)\s*[lm]?\b').firstMatch(part.nameZh);
      final al = (int.tryParse(lenMatch?.group(1) ?? '') ?? 4).clamp(2, 16);
      return PartGeometry(
        kind: PartShapeKind.axle,
        widthStuds: 1,
        lengthStuds: al,
        heightPlates: 2,
        hasTopStuds: false,
        axleLength: al,
      );
    }

    if (cat == '齿轮' || text.contains('gear') || text.contains('齿轮')) {
      final toothMatch = RegExp(r'(\d+)\s*(?:齿|tooth|teeth|t\b)').firstMatch(text);
      final teeth = (int.tryParse(toothMatch?.group(1) ?? '') ?? 16).clamp(8, 40);
      final diameterStuds = (teeth / 8.0).ceil().clamp(2, 6);
      return PartGeometry(
        kind: PartShapeKind.gear,
        widthStuds: diameterStuds,
        lengthStuds: diameterStuds,
        heightPlates: 2,
        hasTopStuds: false,
        gearTeeth: teeth,
      );
    }

    if (cat == '轮' || text.contains('wheel') || text.contains('tyre') || text.contains('tire') || text.contains('轮')) {
      return PartGeometry(
        kind: PartShapeKind.wheel,
        widthStuds: w.clamp(2, 6),
        lengthStuds: 2,
        heightPlates: 6,
        hasTopStuds: false,
      );
    }

    if (cat == '孔臂板' || text.contains('liftarm') || text.contains('孔臂') || text.contains('beam')) {
      final holeMatch = RegExp(r'(\d+)\s*(?:孔|m|l)').firstMatch(text);
      final holes = (int.tryParse(holeMatch?.group(1) ?? '') ?? l).clamp(2, 15);
      return PartGeometry(
        kind: PartShapeKind.technicBeam,
        widthStuds: 1,
        lengthStuds: holes,
        heightPlates: 3,
        hasTopStuds: false,
        holesCount: holes,
      );
    }

    if (cat == '科技砖' || text.contains('technic brick') || (text.contains('孔砖') && !text.contains('孔臂'))) {
      final holes = (l - 1).clamp(1, l);
      return PartGeometry(
        kind: PartShapeKind.technicBrick,
        widthStuds: w.clamp(1, 2),
        lengthStuds: l.clamp(2, 16),
        heightPlates: 3,
        hasTopStuds: true,
        holesCount: holes,
      );
    }

    if (cat == '拱形砖' || text.contains('arch') || text.contains('拱')) {
      return PartGeometry(
        kind: PartShapeKind.arch,
        widthStuds: w.clamp(1, 2),
        lengthStuds: l.clamp(3, 12),
        heightPlates: 3,
        hasTopStuds: true,
      );
    }

    if (cat == '坡面砖' || cat == '楔形砖' || text.contains('slope') || text.contains('坡') || text.contains('斜')) {
      return PartGeometry(
        kind: PartShapeKind.slope,
        widthStuds: w.clamp(1, 6),
        lengthStuds: l.clamp(1, 8),
        heightPlates: text.contains('板') || text.contains('plate') ? 2 : 3,
        hasTopStuds: true,
      );
    }

    if (text.contains('光面') || text.contains('tile')) {
      final isRound = cat == '圆形板' || text.contains('圆') || text.contains('round');
      return PartGeometry(
        kind: isRound ? PartShapeKind.roundPlate : PartShapeKind.tile,
        widthStuds: w,
        lengthStuds: isRound ? w : l,
        heightPlates: 1,
        hasTopStuds: false,
      );
    }

    if (cat == '圆形砖' || (text.contains('圆') && text.contains('砖')) || (text.contains('round') && text.contains('brick'))) {
      return PartGeometry(
        kind: PartShapeKind.roundBrick,
        widthStuds: w.clamp(1, 4),
        lengthStuds: w.clamp(1, 4),
        heightPlates: 3,
        hasTopStuds: true,
      );
    }

    if (cat == '圆形板' || (text.contains('圆') && text.contains('板')) || (text.contains('round') && text.contains('plate'))) {
      return PartGeometry(
        kind: PartShapeKind.roundPlate,
        widthStuds: w.clamp(1, 6),
        lengthStuds: w.clamp(1, 6),
        heightPlates: 1,
        hasTopStuds: true,
      );
    }

    if (cat == '窗' || cat == '门' || text.contains('window') || text.contains('door') || text.contains('窗') || text.contains('门')) {
      return PartGeometry(
        kind: PartShapeKind.windowOrDoor,
        widthStuds: 1,
        lengthStuds: l.clamp(2, 6),
        heightPlates: 9,
        hasTopStuds: true,
      );
    }

    if (cat == '基础板' || cat == '铰链板' || text.contains('板') || text.contains('plate')) {
      return PartGeometry(
        kind: PartShapeKind.plate,
        widthStuds: w,
        lengthStuds: l,
        heightPlates: 1,
        hasTopStuds: !text.contains('光'),
      );
    }

    if (cat == '基础砖' || cat == '铰链砖' || text.contains('砖') || text.contains('brick')) {
      int h = 3;
      if (text.contains('x 2 ') || text.contains('高砖') || text.contains('1x1x2') || text.contains('1x2x2')) {
        h = 6;
      } else if (text.contains('1x1x3') || text.contains('1x2x3') || text.contains('1x1x5')) {
        h = 9;
      }
      return PartGeometry(
        kind: PartShapeKind.brick,
        widthStuds: w,
        lengthStuds: l,
        heightPlates: h,
        hasTopStuds: true,
      );
    }

    return PartGeometry(
      kind: PartShapeKind.generic,
      widthStuds: w.clamp(1, 6),
      lengthStuds: l.clamp(1, 6),
      heightPlates: 3,
      hasTopStuds: false,
    );
  }
}
