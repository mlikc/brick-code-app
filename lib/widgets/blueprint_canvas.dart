import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../models/part_geometry.dart';

enum BlueprintViewMode { all, top, front, side, iso }

enum BlueprintPalette { classicBlue, whitePaper, darkCad }

class BlueprintStyle {
  final Color bg;
  final Color gridMinor;
  final Color gridMajor;
  final Color stroke;
  final Color strokeSecondary;
  final Color fill;
  final Color dim;
  final Color labelBg;
  final Color text;

  const BlueprintStyle({
    required this.bg,
    required this.gridMinor,
    required this.gridMajor,
    required this.stroke,
    required this.strokeSecondary,
    required this.fill,
    required this.dim,
    required this.labelBg,
    required this.text,
  });

  static BlueprintStyle of(BlueprintPalette palette) {
    switch (palette) {
      case BlueprintPalette.classicBlue:
        return const BlueprintStyle(
          bg: Color(0xFF0E4A82),
          gridMinor: Color(0x28A7D3FF),
          gridMajor: Color(0x4FC5E3FF),
          stroke: Color(0xFFF3F8FF),
          strokeSecondary: Color(0xB8CBE6FF),
          fill: Color(0x24FFFFFF),
          dim: Color(0xFFFFD86B),
          labelBg: Color(0xFF0A3762),
          text: Color(0xFFEAF4FF),
        );
      case BlueprintPalette.whitePaper:
        return const BlueprintStyle(
          bg: Color(0xFFFCFDFE),
          gridMinor: Color(0xFFE9EFF6),
          gridMajor: Color(0xFFCBD8E6),
          stroke: Color(0xFF13293D),
          strokeSecondary: Color(0xFF4F6B86),
          fill: Color(0x14165694),
          dim: Color(0xFFD14924),
          labelBg: Color(0xFFF0F4F9),
          text: Color(0xFF1E3A56),
        );
      case BlueprintPalette.darkCad:
        return const BlueprintStyle(
          bg: Color(0xFF0B131E),
          gridMinor: Color(0x1E56A3E6),
          gridMajor: Color(0x3D56A3E6),
          stroke: Color(0xFF7AD7F0),
          strokeSecondary: Color(0x8858A8C2),
          fill: Color(0x1C7AD7F0),
          dim: Color(0xFFFFB74D),
          labelBg: Color(0xFF111D2D),
          text: Color(0xFFD6E9F8),
        );
    }
  }
}

class BlueprintCanvas extends StatelessWidget {
  final BrickPart part;
  final PartGeometry geometry;
  final BlueprintViewMode mode;
  final BlueprintPalette palette;
  final bool showGrid;
  final bool showDimensions;
  final bool showLdu;

  const BlueprintCanvas({
    super.key,
    required this.part,
    required this.geometry,
    this.mode = BlueprintViewMode.all,
    this.palette = BlueprintPalette.classicBlue,
    this.showGrid = true,
    this.showDimensions = true,
    this.showLdu = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = BlueprintStyle.of(palette);
    return Container(
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: style.gridMajor, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _BlueprintPainter(
          part: part,
          geometry: geometry,
          mode: mode,
          style: style,
          showGrid: showGrid,
          showDimensions: showDimensions,
          showLdu: showLdu,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _BlueprintPainter extends CustomPainter {
  final BrickPart part;
  final PartGeometry geometry;
  final BlueprintViewMode mode;
  final BlueprintStyle style;
  final bool showGrid;
  final bool showDimensions;
  final bool showLdu;

  const _BlueprintPainter({
    required this.part,
    required this.geometry,
    required this.mode,
    required this.style,
    required this.showGrid,
    required this.showDimensions,
    required this.showLdu,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) _drawGrid(canvas, size);

    // Outer engineering border frame
    final framePad = 8.0;
    final frameRect = Rect.fromLTWH(
      framePad,
      framePad,
      size.width - framePad * 2,
      size.height - framePad * 2,
    );
    final framePaint = Paint()
      ..color = style.strokeSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(frameRect, framePaint);

    final contentRect = Rect.fromLTWH(
      framePad + 6,
      framePad + 6,
      frameRect.width - 12,
      frameRect.height - 46,
    );

    if (mode == BlueprintViewMode.all) {
      final halfW = contentRect.width / 2;
      final halfH = contentRect.height / 2;
      final divider = Paint()
        ..color = style.gridMajor
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(contentRect.left + halfW, contentRect.top),
        Offset(contentRect.left + halfW, contentRect.bottom),
        divider,
      );
      canvas.drawLine(
        Offset(contentRect.left, contentRect.top + halfH),
        Offset(contentRect.right, contentRect.top + halfH),
        divider,
      );

      _drawQuadrant(
        canvas,
        Rect.fromLTWH(contentRect.left, contentRect.top, halfW, halfH),
        '俯视图 TOP',
        (c, r) => _drawTopView(c, r),
      );
      _drawQuadrant(
        canvas,
        Rect.fromLTWH(contentRect.left + halfW, contentRect.top, halfW, halfH),
        '等轴测 ISO',
        (c, r) => _drawIsoView(c, r),
      );
      _drawQuadrant(
        canvas,
        Rect.fromLTWH(contentRect.left, contentRect.top + halfH, halfW, halfH),
        '正视图 FRONT',
        (c, r) => _drawFrontView(c, r),
      );
      _drawQuadrant(
        canvas,
        Rect.fromLTWH(
          contentRect.left + halfW,
          contentRect.top + halfH,
          halfW,
          halfH,
        ),
        '侧视图 SIDE',
        (c, r) => _drawSideView(c, r),
      );
    } else {
      switch (mode) {
        case BlueprintViewMode.top:
          _drawQuadrant(canvas, contentRect, '俯视图 TOP', _drawTopView);
          break;
        case BlueprintViewMode.front:
          _drawQuadrant(canvas, contentRect, '正视图 FRONT', _drawFrontView);
          break;
        case BlueprintViewMode.side:
          _drawQuadrant(canvas, contentRect, '侧视图 SIDE', _drawSideView);
          break;
        case BlueprintViewMode.iso:
          _drawQuadrant(canvas, contentRect, '等轴测 ISO', _drawIsoView);
          break;
        case BlueprintViewMode.all:
          break;
      }
    }

    _drawTitleBlock(canvas, frameRect);
  }

  void _drawGrid(Canvas canvas, Size size) {
    final minor = Paint()
      ..color = style.gridMinor
      ..strokeWidth = 0.6;
    final major = Paint()
      ..color = style.gridMajor
      ..strokeWidth = 1.0;

    const step = 18.0;
    int i = 0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), i % 4 == 0 ? major : minor);
      i++;
    }
    int j = 0;
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), j % 4 == 0 ? major : minor);
      j++;
    }
  }

  void _drawQuadrant(
    Canvas canvas,
    Rect rect,
    String title,
    void Function(Canvas, Rect) drawFn,
  ) {
    _paintText(
      canvas,
      title,
      Offset(rect.left + 8, rect.top + 6),
      color: style.strokeSecondary,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
    );
    final inner = Rect.fromLTWH(
      rect.left + 12,
      rect.top + 22,
      rect.width - 24,
      rect.height - 28,
    );
    if (inner.width > 20 && inner.height > 20) {
      drawFn(canvas, inner);
    }
  }

  void _drawTitleBlock(Canvas canvas, Rect frame) {
    final bar = Rect.fromLTWH(frame.left, frame.bottom - 34, frame.width, 34);
    canvas.drawRect(bar, Paint()..color = style.labelBg);
    canvas.drawLine(
      Offset(bar.left, bar.top),
      Offset(bar.right, bar.top),
      Paint()
        ..color = style.strokeSecondary
        ..strokeWidth = 1.0,
    );

    final unitLabel = showLdu
        ? '${geometry.widthLdu}×${geometry.lengthLdu}×${geometry.heightLdu} LDU'
        : '${geometry.widthMm.toStringAsFixed(1)}×${geometry.lengthMm.toStringAsFixed(1)}×${geometry.heightMm.toStringAsFixed(1)} mm';

    _paintText(
      canvas,
      '${part.gdsId} / LEGO ${part.legoId}',
      Offset(bar.left + 10, bar.top + 5),
      color: style.text,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
    );
    _paintText(
      canvas,
      '${part.displayName}  ·  ${geometry.shapeLabel}',
      Offset(bar.left + 10, bar.top + 18),
      color: style.strokeSecondary,
      fontSize: 9.5,
    );
    _paintText(
      canvas,
      unitLabel,
      Offset(bar.right - 10, bar.top + 10),
      color: style.dim,
      fontSize: 10,
      fontWeight: FontWeight.w700,
      alignRight: true,
    );
  }

  Paint get _strokePaint => Paint()
    ..color = style.stroke
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeJoin = StrokeJoin.round;

  Paint get _thinPaint => Paint()
    ..color = style.strokeSecondary
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  Paint get _fillPaint => Paint()
    ..color = style.fill
    ..style = PaintingStyle.fill;

  String _fmtMm(double studs, {bool isHeight = false}) {
    if (showLdu) {
      return isHeight
          ? '${(studs * 8).round()}LDU'
          : '${(studs * 20).round()}LDU';
    }
    final mm = isHeight ? studs * 3.2 : studs * 8.0;
    return '${mm.toStringAsFixed(mm == mm.roundToDouble() ? 0 : 1)}mm';
  }

  void _drawTopView(Canvas canvas, Rect bounds) {
    final dimPad = showDimensions ? 24.0 : 8.0;
    final availW = (bounds.width - dimPad * 1.4).clamp(16.0, 9999.0);
    final availH = (bounds.height - dimPad * 1.4).clamp(16.0, 9999.0);

    if (geometry.kind == PartShapeKind.gear) {
      final radius = math.min(availW, availH) * 0.42;
      final center = bounds.center;
      _drawGearOutline(canvas, center, radius, geometry.gearTeeth);
      if (showDimensions) {
        _drawHDim(
          canvas,
          center.dx - radius,
          center.dx + radius,
          center.dy + radius + 12,
          'Ø${(geometry.gearTeeth * 1.6 + 2).toStringAsFixed(1)}mm (${geometry.gearTeeth}T)',
        );
      }
      return;
    }

    if (geometry.kind == PartShapeKind.axle) {
      final len = geometry.axleLength.toDouble();
      final unit = math.min(availW / len, availH / 2.2);
      final w = len * unit;
      final h = math.max(unit * 0.55, 8.0);
      final rect = Rect.fromCenter(center: bounds.center, width: w, height: h);
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);
      // Center rib line for cross-axle
      canvas.drawLine(
        Offset(rect.left, rect.center.dy),
        Offset(rect.right, rect.center.dy),
        _thinPaint,
      );
      if (showDimensions) {
        _drawHDim(
          canvas,
          rect.left,
          rect.right,
          rect.bottom + 14,
          '${geometry.axleLength}L / ${_fmtMm(len)}',
        );
      }
      return;
    }

    final l = geometry.lengthStuds.toDouble();
    final w = geometry.widthStuds.toDouble();
    final unit = math.min(availW / l, availH / w);
    final boxW = l * unit;
    final boxH = w * unit;
    final rect = Rect.fromCenter(
      center: Offset(bounds.center.dx - 2, bounds.center.dy - (showDimensions ? 6 : 0)),
      width: boxW,
      height: boxH,
    );

    if (geometry.kind == PartShapeKind.roundBrick ||
        geometry.kind == PartShapeKind.roundPlate ||
        geometry.kind == PartShapeKind.wheel) {
      final r = math.min(boxW, boxH) / 2;
      canvas.drawCircle(rect.center, r, _fillPaint);
      canvas.drawCircle(rect.center, r, _strokePaint);
      canvas.drawCircle(rect.center, r * 0.62, _thinPaint);
      if (geometry.hasTopStuds) {
        canvas.drawCircle(rect.center, r * 0.36, _strokePaint);
      } else {
        // Axle hole center mark
        canvas.drawLine(
          Offset(rect.center.dx - r - 5, rect.center.dy),
          Offset(rect.center.dx + r + 5, rect.center.dy),
          _thinPaint,
        );
        canvas.drawLine(
          Offset(rect.center.dx, rect.center.dy - r - 5),
          Offset(rect.center.dx, rect.center.dy + r + 5),
          _thinPaint,
        );
      }
    } else if (geometry.kind == PartShapeKind.technicBeam) {
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(boxH / 2));
      canvas.drawRRect(rr, _fillPaint);
      canvas.drawRRect(rr, _strokePaint);
      for (int i = 0; i < geometry.lengthStuds; i++) {
        final cx = rect.left + (i + 0.5) * unit;
        final cy = rect.center.dy;
        canvas.drawCircle(Offset(cx, cy), unit * 0.30, _strokePaint);
        canvas.drawCircle(Offset(cx, cy), unit * 0.38, _thinPaint);
      }
    } else {
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);

      if (geometry.hasTopStuds) {
        for (int ix = 0; ix < geometry.lengthStuds; ix++) {
          for (int iy = 0; iy < geometry.widthStuds; iy++) {
            final cx = rect.left + (ix + 0.5) * unit;
            final cy = rect.top + (iy + 0.5) * unit;
            canvas.drawCircle(Offset(cx, cy), unit * 0.30, _strokePaint);
            canvas.drawCircle(Offset(cx, cy), unit * 0.14, _thinPaint);
          }
        }
      } else {
        // Tile inner bezel
        final innerPad = unit * 0.12;
        canvas.drawRect(rect.deflate(innerPad.clamp(2, 6)), _thinPaint);
      }

      if (geometry.kind == PartShapeKind.slope) {
        // Slope ridge line
        final ridgeX = rect.left + unit;
        canvas.drawLine(
          Offset(ridgeX, rect.top),
          Offset(ridgeX, rect.bottom),
          _strokePaint,
        );
      }
    }

    if (showDimensions) {
      _drawHDim(
        canvas,
        rect.left,
        rect.right,
        rect.bottom + 14,
        '${geometry.lengthStuds}P (${_fmtMm(l)})',
      );
      _drawVDim(
        canvas,
        rect.top,
        rect.bottom,
        rect.right + 14,
        '${geometry.widthStuds}P',
      );
    }
  }

  void _drawFrontView(Canvas canvas, Rect bounds) {
    final dimPad = showDimensions ? 24.0 : 8.0;
    final availW = (bounds.width - dimPad * 1.4).clamp(16.0, 9999.0);
    final availH = (bounds.height - dimPad * 1.6).clamp(16.0, 9999.0);

    if (geometry.kind == PartShapeKind.gear) {
      final d = math.min(availW * 0.72, availH * 0.85);
      final t = math.max(d * 0.22, 10.0);
      final rect = Rect.fromCenter(center: bounds.center, width: d, height: t);
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);
      for (int i = -3; i <= 3; i++) {
        final x = rect.center.dx + i * (d / 8);
        canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), _thinPaint);
      }
      if (showDimensions) {
        _drawHDim(canvas, rect.left, rect.right, rect.bottom + 14, '${geometry.gearTeeth}齿');
      }
      return;
    }

    if (geometry.kind == PartShapeKind.axle) {
      final len = geometry.axleLength.toDouble();
      final unit = math.min(availW / len, availH / 2.2);
      final w = len * unit;
      final h = math.max(unit * 0.55, 8.0);
      final rect = Rect.fromCenter(center: bounds.center, width: w, height: h);
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);
      canvas.drawLine(Offset(rect.left, rect.top + h * 0.25), Offset(rect.right, rect.top + h * 0.25), _thinPaint);
      canvas.drawLine(Offset(rect.left, rect.bottom - h * 0.25), Offset(rect.right, rect.bottom - h * 0.25), _thinPaint);
      if (showDimensions) {
        _drawHDim(canvas, rect.left, rect.right, rect.bottom + 14, '${geometry.axleLength}L');
      }
      return;
    }

    final l = geometry.lengthStuds.toDouble();
    final hPlates = geometry.heightPlates.toDouble();
    final hUnits = hPlates * 0.4; // 1 brick (3 plates) = 1.2 studs
    final unit = math.min(availW / l, availH / (hUnits + 0.4));
    final boxW = l * unit;
    final boxH = math.max(hUnits * unit, 10.0);
    final rect = Rect.fromCenter(
      center: Offset(bounds.center.dx - 4, bounds.center.dy + (showDimensions ? 2 : 0)),
      width: boxW,
      height: boxH,
    );

    if (geometry.kind == PartShapeKind.slope) {
      final path = Path()
        ..moveTo(rect.left, rect.bottom)
        ..lineTo(rect.left, rect.top)
        ..lineTo(rect.left + unit.clamp(8.0, boxW * 0.65), rect.top)
        ..lineTo(rect.right, rect.bottom - math.min(boxH * 0.22, 10))
        ..lineTo(rect.right, rect.bottom)
        ..close();
      canvas.drawPath(path, _fillPaint);
      canvas.drawPath(path, _strokePaint);
    } else if (geometry.kind == PartShapeKind.arch) {
      final path = Path()
        ..moveTo(rect.left, rect.bottom)
        ..lineTo(rect.left, rect.top)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.right - unit * 0.65, rect.bottom)
        ..arcToPoint(
          Offset(rect.left + unit * 0.65, rect.bottom),
          radius: Radius.circular((boxW - unit * 1.3) * 0.55),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, _fillPaint);
      canvas.drawPath(path, _strokePaint);
    } else if (geometry.kind == PartShapeKind.windowOrDoor) {
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);
      final inner = rect.deflate(math.min(unit * 0.25, 8));
      canvas.drawRect(inner, _strokePaint);
      canvas.drawLine(Offset(inner.center.dx, inner.top), Offset(inner.center.dx, inner.bottom), _thinPaint);
      canvas.drawLine(Offset(inner.left, inner.center.dy), Offset(inner.right, inner.center.dy), _thinPaint);
    } else if (geometry.kind == PartShapeKind.technicBeam) {
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(boxH * 0.35));
      canvas.drawRRect(rr, _fillPaint);
      canvas.drawRRect(rr, _strokePaint);
      for (int i = 0; i < geometry.lengthStuds; i++) {
        final cx = rect.left + (i + 0.5) * unit;
        canvas.drawCircle(Offset(cx, rect.center.dy), math.min(unit * 0.28, boxH * 0.30), _strokePaint);
      }
    } else {
      canvas.drawRect(rect, _fillPaint);
      canvas.drawRect(rect, _strokePaint);

      // Internal hollow wall dashed hints
      if (geometry.kind == PartShapeKind.brick ||
          geometry.kind == PartShapeKind.technicBrick) {
        for (int i = 0; i < geometry.holesCount; i++) {
          final cx = rect.left + (i + 1.0) * unit;
          if (cx < rect.right - unit * 0.2) {
            canvas.drawCircle(
              Offset(cx, rect.center.dy + boxH * 0.04),
              math.min(unit * 0.29, boxH * 0.27),
              _strokePaint,
            );
          }
        }
      }

      if (geometry.hasTopStuds) {
        final studH = math.max(unit * 0.21, 3.0);
        final studW = unit * 0.60;
        for (int i = 0; i < geometry.lengthStuds; i++) {
          final sx = rect.left + (i + 0.5) * unit - studW / 2;
          final sRect = Rect.fromLTWH(sx, rect.top - studH, studW, studH);
          canvas.drawRect(sRect, _fillPaint);
          canvas.drawRect(sRect, _strokePaint);
        }
      }
    }

    if (showDimensions) {
      _drawHDim(
        canvas,
        rect.left,
        rect.right,
        rect.bottom + 14,
        _fmtMm(l),
      );
      _drawVDim(
        canvas,
        rect.top,
        rect.bottom,
        rect.right + 14,
        _fmtMm(hPlates, isHeight: true),
      );
    }
  }

  void _drawSideView(Canvas canvas, Rect bounds) {
    final dimPad = showDimensions ? 24.0 : 8.0;
    final availW = (bounds.width - dimPad * 1.4).clamp(16.0, 9999.0);
    final availH = (bounds.height - dimPad * 1.6).clamp(16.0, 9999.0);

    if (geometry.kind == PartShapeKind.axle) {
      // Show iconic LEGO "+" cross section!
      final r = math.min(availW, availH) * 0.34;
      final t = r * 0.36;
      final c = bounds.center;
      final path = Path()
        ..moveTo(c.dx - t, c.dy - r)
        ..lineTo(c.dx + t, c.dy - r)
        ..lineTo(c.dx + t, c.dy - t)
        ..lineTo(c.dx + r, c.dy - t)
        ..lineTo(c.dx + r, c.dy + t)
        ..lineTo(c.dx + t, c.dy + t)
        ..lineTo(c.dx + t, c.dy + r)
        ..lineTo(c.dx - t, c.dy + r)
        ..lineTo(c.dx - t, c.dy + t)
        ..lineTo(c.dx - r, c.dy + t)
        ..lineTo(c.dx - r, c.dy - t)
        ..lineTo(c.dx - t, c.dy - t)
        ..close();
      canvas.drawPath(path, _fillPaint);
      canvas.drawPath(path, _strokePaint);
      if (showDimensions) {
        _drawHDim(canvas, c.dx - r, c.dx + r, c.dy + r + 14, 'Ø4.8mm 十字');
      }
      return;
    }

    final w = geometry.widthStuds.toDouble();
    final hPlates = geometry.heightPlates.toDouble();
    final hUnits = hPlates * 0.4;
    final unit = math.min(availW / w, availH / (hUnits + 0.4));
    final boxW = w * unit;
    final boxH = math.max(hUnits * unit, 10.0);
    final rect = Rect.fromCenter(
      center: Offset(bounds.center.dx - 4, bounds.center.dy + (showDimensions ? 2 : 0)),
      width: boxW,
      height: boxH,
    );

    canvas.drawRect(rect, _fillPaint);
    canvas.drawRect(rect, _strokePaint);

    // Inner cross-section dashed tube hint
    if (geometry.widthStuds >= 1 && geometry.heightPlates >= 1) {
      final inset = math.min(unit * 0.16, 6.0);
      final inner = Rect.fromLTRB(
        rect.left + inset,
        rect.top + inset,
        rect.right - inset,
        rect.bottom,
      );
      if (inner.width > 4 && inner.height > 4) {
        canvas.drawRect(inner, _thinPaint);
      }
    }

    if (geometry.hasTopStuds) {
      final studH = math.max(unit * 0.21, 3.0);
      final studW = unit * 0.60;
      for (int i = 0; i < geometry.widthStuds; i++) {
        final sx = rect.left + (i + 0.5) * unit - studW / 2;
        final sRect = Rect.fromLTWH(sx, rect.top - studH, studW, studH);
        canvas.drawRect(sRect, _fillPaint);
        canvas.drawRect(sRect, _strokePaint);
      }
    }

    if (showDimensions) {
      _drawHDim(canvas, rect.left, rect.right, rect.bottom + 14, _fmtMm(w));
      _drawVDim(
        canvas,
        rect.top,
        rect.bottom,
        rect.right + 14,
        _fmtMm(hPlates, isHeight: true),
      );
    }
  }

  void _drawIsoView(Canvas canvas, Rect bounds) {
    final l = geometry.lengthStuds.clamp(1, 6).toDouble();
    final w = geometry.widthStuds.clamp(1, 4).toDouble();
    final h = (geometry.heightPlates * 0.42).clamp(0.45, 2.6);

    final isoCos = 0.866;
    final isoSin = 0.5;
    final totalW = (l + w) * isoCos;
    final totalH = (l + w) * isoSin + h + 0.6;
    final unit = math.min(bounds.width * 0.78 / totalW, bounds.height * 0.78 / totalH);

    Offset iso(double x, double y, double z) {
      final px = (x - y) * isoCos * unit;
      final py = ((x + y) * isoSin - z) * unit;
      return Offset(bounds.center.dx + px - (l - w) * isoCos * unit * 0.5,
          bounds.center.dy + py - ((l + w) * isoSin - h) * unit * 0.5);
    }

    if (geometry.kind == PartShapeKind.gear) {
      _drawGearOutline(
        canvas,
        bounds.center,
        math.min(bounds.width, bounds.height) * 0.34,
        geometry.gearTeeth,
      );
      return;
    }

    final p000 = iso(0, 0, 0);
    final pL00 = iso(l, 0, 0);
    final pLW0 = iso(l, w, 0);
    final p0W0 = iso(0, w, 0);
    final p00H = iso(0, 0, h);
    final pL0H = iso(l, 0, h);
    final pLWH = iso(l, w, h);
    final p0WH = iso(0, w, h);

    // Top face
    final top = Path()
      ..moveTo(p00H.dx, p00H.dy)
      ..lineTo(pL0H.dx, pL0H.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(p0WH.dx, p0WH.dy)
      ..close();
    // Right face
    final right = Path()
      ..moveTo(pL0H.dx, pL0H.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(pLW0.dx, pLW0.dy)
      ..lineTo(pL00.dx, pL00.dy)
      ..close();
    // Left face
    final left = Path()
      ..moveTo(p0WH.dx, p0WH.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(pLW0.dx, pLW0.dy)
      ..lineTo(p0W0.dx, p0W0.dy)
      ..close();

    canvas.drawPath(left, Paint()..color = style.fill.withValues(alpha: 0.22));
    canvas.drawPath(right, Paint()..color = style.fill.withValues(alpha: 0.14));
    canvas.drawPath(top, Paint()..color = style.fill.withValues(alpha: 0.30));

    // Hidden edges
    canvas.drawLine(p000, pL00, _thinPaint);
    canvas.drawLine(p000, p0W0, _thinPaint);
    canvas.drawLine(p000, p00H, _thinPaint);

    canvas.drawPath(left, _strokePaint);
    canvas.drawPath(right, _strokePaint);
    canvas.drawPath(top, _strokePaint);

    if (geometry.hasTopStuds) {
      final studR = unit * 0.25;
      for (int ix = 0; ix < l.round(); ix++) {
        for (int iy = 0; iy < w.round(); iy++) {
          final sc = iso(ix + 0.5, iy + 0.5, h);
          final scTop = iso(ix + 0.5, iy + 0.5, h + 0.22);
          final baseOval = Rect.fromCenter(
            center: sc,
            width: studR * 2,
            height: studR * 1.15,
          );
          final topOval = Rect.fromCenter(
            center: scTop,
            width: studR * 2,
            height: studR * 1.15,
          );
          canvas.drawOval(baseOval, _thinPaint);
          canvas.drawLine(
            Offset(sc.dx - studR, sc.dy),
            Offset(scTop.dx - studR, scTop.dy),
            _strokePaint,
          );
          canvas.drawLine(
            Offset(sc.dx + studR, sc.dy),
            Offset(scTop.dx + studR, scTop.dy),
            _strokePaint,
          );
          canvas.drawOval(topOval, _fillPaint);
          canvas.drawOval(topOval, _strokePaint);
        }
      }
    }
  }

  void _drawGearOutline(Canvas canvas, Offset center, double radius, int teeth) {
    final safeTeeth = teeth.clamp(8, 36);
    final outer = radius;
    final inner = radius * 0.80;
    final path = Path();
    for (int i = 0; i < safeTeeth; i++) {
      final a0 = (i / safeTeeth) * math.pi * 2;
      final step = (math.pi * 2) / safeTeeth;
      final pts = [
        Offset(center.dx + math.cos(a0) * inner, center.dy + math.sin(a0) * inner),
        Offset(center.dx + math.cos(a0 + step * 0.18) * outer, center.dy + math.sin(a0 + step * 0.18) * outer),
        Offset(center.dx + math.cos(a0 + step * 0.48) * outer, center.dy + math.sin(a0 + step * 0.48) * outer),
        Offset(center.dx + math.cos(a0 + step * 0.66) * inner, center.dy + math.sin(a0 + step * 0.66) * inner),
      ];
      if (i == 0) {
        path.moveTo(pts[0].dx, pts[0].dy);
      } else {
        path.lineTo(pts[0].dx, pts[0].dy);
      }
      path.lineTo(pts[1].dx, pts[1].dy);
      path.lineTo(pts[2].dx, pts[2].dy);
      path.lineTo(pts[3].dx, pts[3].dy);
    }
    path.close();
    canvas.drawPath(path, _fillPaint);
    canvas.drawPath(path, _strokePaint);
    // Pitch circle
    canvas.drawCircle(center, (outer + inner) * 0.5, _thinPaint);
    // Center axle cross hole
    final r = radius * 0.22;
    final t = r * 0.36;
    final cross = Path()
      ..moveTo(center.dx - t, center.dy - r)
      ..lineTo(center.dx + t, center.dy - r)
      ..lineTo(center.dx + t, center.dy - t)
      ..lineTo(center.dx + r, center.dy - t)
      ..lineTo(center.dx + r, center.dy + t)
      ..lineTo(center.dx + t, center.dy + t)
      ..lineTo(center.dx + t, center.dy + r)
      ..lineTo(center.dx - t, center.dy + r)
      ..lineTo(center.dx - t, center.dy + t)
      ..lineTo(center.dx - r, center.dy + t)
      ..lineTo(center.dx - r, center.dy - t)
      ..lineTo(center.dx - t, center.dy - t)
      ..close();
    canvas.drawPath(cross, _strokePaint);
  }

  void _drawHDim(Canvas canvas, double x1, double x2, double y, String text) {
    final p = Paint()
      ..color = style.dim
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x1, y - 5), Offset(x1, y + 4), p);
    canvas.drawLine(Offset(x2, y - 5), Offset(x2, y + 4), p);
    canvas.drawLine(Offset(x1, y), Offset(x2, y), p);
    // Arrows
    canvas.drawLine(Offset(x1, y), Offset(x1 + 4, y - 2.5), p);
    canvas.drawLine(Offset(x1, y), Offset(x1 + 4, y + 2.5), p);
    canvas.drawLine(Offset(x2, y), Offset(x2 - 4, y - 2.5), p);
    canvas.drawLine(Offset(x2, y), Offset(x2 - 4, y + 2.5), p);

    _paintText(
      canvas,
      text,
      Offset((x1 + x2) / 2, y - 12),
      color: style.dim,
      fontSize: 9.0,
      fontWeight: FontWeight.w700,
      center: true,
    );
  }

  void _drawVDim(Canvas canvas, double y1, double y2, double x, String text) {
    final p = Paint()
      ..color = style.dim
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x - 5, y1), Offset(x + 4, y1), p);
    canvas.drawLine(Offset(x - 5, y2), Offset(x + 4, y2), p);
    canvas.drawLine(Offset(x, y1), Offset(x, y2), p);
    _paintText(
      canvas,
      text,
      Offset(x + 4, (y1 + y2) / 2 - 5),
      color: style.dim,
      fontSize: 8.5,
      fontWeight: FontWeight.w700,
    );
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset offset, {
    required Color color,
    double fontSize = 10,
    FontWeight fontWeight = FontWeight.w500,
    bool center = false,
    bool alignRight = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: 1.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var dx = offset.dx;
    if (center) dx -= tp.width / 2;
    if (alignRight) dx -= tp.width;
    tp.paint(canvas, Offset(dx, offset.dy));
  }

  @override
  bool shouldRepaint(covariant _BlueprintPainter old) =>
      old.part.gdsId != part.gdsId ||
      old.mode != mode ||
      old.style.bg != style.bg ||
      old.showGrid != showGrid ||
      old.showDimensions != showDimensions ||
      old.showLdu != showLdu;
}
