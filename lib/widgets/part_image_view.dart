import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/brick_part.dart';
import '../models/part_geometry.dart';

enum PartImageSource { gobricks, rebrickable }

/// Loads real GoBricks or Rebrickable/LDraw part images with a crisp
/// procedural 3D-shaded brick fallback when offline or unavailable.
class PartImageView extends StatelessWidget {
  final BrickPart part;
  final BrickColor? color;
  final PartImageSource source;
  final BoxFit fit;
  final double padding;

  const PartImageView({
    super.key,
    required this.part,
    this.color,
    this.source = PartImageSource.gobricks,
    this.fit = BoxFit.contain,
    this.padding = 6,
  });

  @override
  Widget build(BuildContext context) {
    final gdsCode = color?.gds ?? part.defaultColorId;
    final ldrCode = color?.ldr ?? '0';

    final primaryUrl = source == PartImageSource.gobricks
        ? part.gobricksImageUrl(gdsCode)
        : part.rebrickableImageUrl(ldrCode);

    final secondaryUrl = source == PartImageSource.gobricks
        ? part.rebrickableImageUrl(ldrCode)
        : part.gobricksImageUrl(gdsCode);

    return Padding(
      padding: EdgeInsets.all(padding),
      child: Image.network(
        primaryUrl,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Center(
            child: _FallbackIsoBrick(
              part: part,
              color: color?.solidColor ?? const Color(0xFF607D8B),
              opacity: 0.45,
            ),
          );
        },
        errorBuilder: (context, _, _) {
          if (secondaryUrl != primaryUrl && secondaryUrl.isNotEmpty) {
            return Image.network(
              secondaryUrl,
              fit: fit,
              errorBuilder: (context, _, _) => _FallbackIsoBrick(
                part: part,
                color: color?.solidColor ?? const Color(0xFF4A78A8),
              ),
            );
          }
          return _FallbackIsoBrick(
            part: part,
            color: color?.solidColor ?? const Color(0xFF4A78A8),
          );
        },
      ),
    );
  }
}

class _FallbackIsoBrick extends StatelessWidget {
  final BrickPart part;
  final Color color;
  final double opacity;

  const _FallbackIsoBrick({
    required this.part,
    required this.color,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: CustomPaint(
        painter: _ShadedIsoPainter(
          geometry: PartGeometry.fromPart(part),
          baseColor: color,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ShadedIsoPainter extends CustomPainter {
  final PartGeometry geometry;
  final Color baseColor;

  _ShadedIsoPainter({required this.geometry, required this.baseColor});

  Color _shift(Color c, double factor) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness * factor).clamp(0.08, 0.96))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final l = geometry.lengthStuds.clamp(1, 5).toDouble();
    final w = geometry.widthStuds.clamp(1, 3).toDouble();
    final h = (geometry.heightPlates * 0.44).clamp(0.45, 2.2);

    final isoCos = 0.866;
    final isoSin = 0.5;
    final totalW = (l + w) * isoCos;
    final totalH = (l + w) * isoSin + h + 0.5;
    final unit = math.min(size.width * 0.82 / totalW, size.height * 0.82 / totalH);

    Offset iso(double x, double y, double z) {
      final px = (x - y) * isoCos * unit;
      final py = ((x + y) * isoSin - z) * unit;
      return Offset(
        size.width / 2 + px - (l - w) * isoCos * unit * 0.5,
        size.height / 2 + py - ((l + w) * isoSin - h) * unit * 0.5,
      );
    }

    final topColor = _shift(baseColor, 1.15);
    final leftColor = _shift(baseColor, 0.92);
    final rightColor = _shift(baseColor, 0.72);
    final outline = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final pL00 = iso(l, 0, 0);
    final pLW0 = iso(l, w, 0);
    final p0W0 = iso(0, w, 0);
    final p00H = iso(0, 0, h);
    final pL0H = iso(l, 0, h);
    final pLWH = iso(l, w, h);
    final p0WH = iso(0, w, h);

    final left = Path()
      ..moveTo(p0WH.dx, p0WH.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(pLW0.dx, pLW0.dy)
      ..lineTo(p0W0.dx, p0W0.dy)
      ..close();
    final right = Path()
      ..moveTo(pL0H.dx, pL0H.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(pLW0.dx, pLW0.dy)
      ..lineTo(pL00.dx, pL00.dy)
      ..close();
    final top = Path()
      ..moveTo(p00H.dx, p00H.dy)
      ..lineTo(pL0H.dx, pL0H.dy)
      ..lineTo(pLWH.dx, pLWH.dy)
      ..lineTo(p0WH.dx, p0WH.dy)
      ..close();

    canvas.drawPath(left, Paint()..color = leftColor);
    canvas.drawPath(right, Paint()..color = rightColor);
    canvas.drawPath(top, Paint()..color = topColor);
    canvas.drawPath(left, outline);
    canvas.drawPath(right, outline);
    canvas.drawPath(top, outline);

    if (geometry.hasTopStuds) {
      final studR = unit * 0.25;
      for (int ix = 0; ix < l.round(); ix++) {
        for (int iy = 0; iy < w.round(); iy++) {
          final b = iso(ix + 0.5, iy + 0.5, h);
          final t = iso(ix + 0.5, iy + 0.5, h + 0.2);
          final body = Path()
            ..moveTo(b.dx - studR, b.dy)
            ..lineTo(t.dx - studR, t.dy)
            ..lineTo(t.dx + studR, t.dy)
            ..lineTo(b.dx + studR, b.dy)
            ..close();
          canvas.drawPath(body, Paint()..color = leftColor);
          final topOval = Rect.fromCenter(
            center: t,
            width: studR * 2,
            height: studR * 1.15,
          );
          canvas.drawOval(topOval, Paint()..color = topColor);
          canvas.drawOval(topOval, outline);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ShadedIsoPainter old) =>
      old.baseColor != baseColor || old.geometry.kind != geometry.kind;
}
