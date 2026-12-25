import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../theme/smena_theme.dart';

class SettingsBanner extends StatelessWidget {
  const SettingsBanner({
    super.key,
    required this.l10n,
    this.onTap,
  });

  final SmenaL10n l10n;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 214,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF2896F6),
                Color(0xFF1E88E5),
                Color(0xFF1672CE),
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: _SmenaEditorialBannerPainter()),
              // Subtle bottom label pill identifying the open-source app
              Positioned(
                left: 14,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 0.7,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 13,
                        color: Color(0xFFFFD86B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.isRu
                            ? 'Smena Open Source • MIT'
                            : 'Smena Open Source • MIT',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 14,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    l10n.isRu ? 'Без рекламы и PRO' : 'Free • No Ads',
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Original geometric editorial vector illustration depicting an open shift
/// calendar, glowing sun, crescent moon, shift pills, ribbons, and sparkles.
class _SmenaEditorialBannerPainter extends CustomPainter {
  const _SmenaEditorialBannerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Soft atmospheric radial glows behind sun and moon
    final sunGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFDF73).withValues(alpha: 0.34),
          const Color(0xFFFFDF73).withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(w * 0.50, h * 0.24), radius: w * 0.30),
      );
    canvas.drawCircle(Offset(w * 0.50, h * 0.24), w * 0.30, sunGlow);

    final cornerCirclePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.08, h * 0.14), h * 0.32, cornerCirclePaint);
    canvas.drawCircle(Offset(w * 0.92, h * 0.85), h * 0.36, cornerCirclePaint);

    // 2. Curved schedule ribbon arcs in background
    final ribbonPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final leftRibbon = Path()
      ..moveTo(w * 0.02, h * 0.72)
      ..cubicTo(w * 0.10, h * 0.12, w * 0.24, h * 0.10, w * 0.34, h * 0.30);
    canvas.drawPath(leftRibbon, ribbonPaint);

    final rightRibbon = Path()
      ..moveTo(w * 0.66, h * 0.26)
      ..cubicTo(w * 0.78, h * 0.06, w * 0.92, h * 0.24, w * 0.98, h * 0.70);
    canvas.drawPath(rightRibbon, ribbonPaint);

    // Small timeline tick marks along ribbons
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final t = i / 5;
      final lx = _lerp(w * 0.06, w * 0.28, t);
      final ly = h * (0.48 - 0.26 * math.sin(t * math.pi));
      canvas.drawCircle(Offset(lx, ly), 2.2, tickPaint..style = PaintingStyle.fill);

      final rx = _lerp(w * 0.72, w * 0.94, t);
      final ry = h * (0.34 - 0.16 * math.sin(t * math.pi));
      canvas.drawCircle(Offset(rx, ry), 2.0, tickPaint);
    }

    // 3. Soft translucent drifting clouds
    _drawCloud(canvas, Offset(w * 0.15, h * 0.32), 26, Colors.white.withValues(alpha: 0.24));
    _drawCloud(canvas, Offset(w * 0.85, h * 0.29), 22, Colors.white.withValues(alpha: 0.22));
    _drawCloud(canvas, Offset(w * 0.80, h * 0.76), 18, Colors.white.withValues(alpha: 0.16));

    // 4. Open shift calendar book (center hero element)
    final bookCenterX = w * 0.50;
    final bookTop = h * 0.34;
    final bookBottom = h * 0.80;
    final halfWidth = w * 0.34;

    // Book shadow
    final shadowPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            bookCenterX - halfWidth + 2,
            bookTop + 8,
            bookCenterX + halfWidth + 2,
            bookBottom + 10,
          ),
          const Radius.circular(18),
        ),
      );
    canvas.drawPath(
      shadowPath,
      Paint()..color = const Color(0xFF0B3F7A).withValues(alpha: 0.30),
    );

    // Book cover backing
    final coverRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        bookCenterX - halfWidth - 5,
        bookTop + 4,
        bookCenterX + halfWidth + 5,
        bookBottom + 5,
      ),
      const Radius.circular(16),
    );
    canvas.drawRRect(coverRect, Paint()..color = const Color(0xFF172C5E));

    // Left curved open page
    final leftPage = Path()
      ..moveTo(bookCenterX, bookTop + 4)
      ..quadraticBezierTo(
        bookCenterX - halfWidth * 0.5,
        bookTop - 8,
        bookCenterX - halfWidth,
        bookTop + 4,
      )
      ..lineTo(bookCenterX - halfWidth, bookBottom - 2)
      ..quadraticBezierTo(
        bookCenterX - halfWidth * 0.5,
        bookBottom - 10,
        bookCenterX,
        bookBottom,
      )
      ..close();
    canvas.drawPath(leftPage, Paint()..color = const Color(0xFFF6F9FF));

    // Right curved open page
    final rightPage = Path()
      ..moveTo(bookCenterX, bookTop + 4)
      ..quadraticBezierTo(
        bookCenterX + halfWidth * 0.5,
        bookTop - 8,
        bookCenterX + halfWidth,
        bookTop + 4,
      )
      ..lineTo(bookCenterX + halfWidth, bookBottom - 2)
      ..quadraticBezierTo(
        bookCenterX + halfWidth * 0.5,
        bookBottom - 10,
        bookCenterX,
        bookBottom,
      )
      ..close();
    canvas.drawPath(rightPage, Paint()..color = const Color(0xFFEDF3FC));

    // Spine crease
    canvas.drawLine(
      Offset(bookCenterX, bookTop + 4),
      Offset(bookCenterX, bookBottom),
      Paint()
        ..color = const Color(0xFFBFD3F0)
        ..strokeWidth = 2.0,
    );

    // Subtle grid lines on left page
    final gridPaint = Paint()
      ..color = const Color(0xFFC9DBF5)
      ..strokeWidth = 1.0;

    final leftInnerL = bookCenterX - halfWidth + 14;
    final leftInnerR = bookCenterX - 10;
    for (var i = 0; i < 3; i++) {
      final y = _lerp(bookTop + 18, bookBottom - 18, i / 2.2);
      canvas.drawLine(Offset(leftInnerL, y), Offset(leftInnerR, y), gridPaint);
    }
    for (var c = 1; c < 3; c++) {
      final x = _lerp(leftInnerL, leftInnerR, c / 3);
      canvas.drawLine(Offset(x, bookTop + 10), Offset(x, bookBottom - 12), gridPaint);
    }

    // Subtle grid lines on right page
    final rightInnerL = bookCenterX + 10;
    final rightInnerR = bookCenterX + halfWidth - 14;
    for (var i = 0; i < 3; i++) {
      final y = _lerp(bookTop + 18, bookBottom - 18, i / 2.2);
      canvas.drawLine(Offset(rightInnerL, y), Offset(rightInnerR, y), gridPaint);
    }
    for (var c = 1; c < 3; c++) {
      final x = _lerp(rightInnerL, rightInnerR, c / 3);
      canvas.drawLine(Offset(x, bookTop + 10), Offset(x, bookBottom - 12), gridPaint);
    }

    // Colorful shift pills inside left page
    _drawPill(canvas, Rect.fromLTWH(leftInnerL + 2, bookTop + 21, 24, 9), const Color(0xFFFF5C72));
    _drawPill(canvas, Rect.fromLTWH(leftInnerL + 30, bookTop + 21, 24, 9), const Color(0xFFFF5C72));
    _drawPill(canvas, Rect.fromLTWH(leftInnerL + 30, bookTop + 46, 24, 9), const Color(0xFF6C8CFF));
    _drawPill(canvas, Rect.fromLTWH(leftInnerL + 58, bookTop + 46, 22, 9), const Color(0xFF6C8CFF));
    _drawPill(canvas, Rect.fromLTWH(leftInnerL + 2, bookTop + 69, 34, 8), const Color(0xFFF4AF37));

    // Colorful shift pills inside right page
    _drawPill(canvas, Rect.fromLTWH(rightInnerL + 4, bookTop + 21, 24, 9), const Color(0xFF6C8CFF));
    _drawPill(canvas, Rect.fromLTWH(rightInnerL + 34, bookTop + 21, 26, 9), const Color(0xFF34C759));
    _drawPill(canvas, Rect.fromLTWH(rightInnerL + 4, bookTop + 46, 26, 9), const Color(0xFFF4AF37));
    _drawPill(canvas, Rect.fromLTWH(rightInnerL + 36, bookTop + 46, 26, 9), const Color(0xFFFF5C72));
    _drawPill(canvas, Rect.fromLTWH(rightInnerL + 28, bookTop + 69, 34, 8), const Color(0xFF3E7BFA));

    // Decorative floating calendar ring tabs along book spine top
    final tabPaint = Paint()..color = const Color(0xFF172C5E);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(bookCenterX - halfWidth * 0.62, bookTop - 1), width: 6, height: 14),
        const Radius.circular(3),
      ),
      tabPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(bookCenterX + halfWidth * 0.62, bookTop - 1), width: 6, height: 14),
        const Radius.circular(3),
      ),
      tabPaint,
    );

    // 5. Golden Sun (floating upper left-center)
    final sunCenter = Offset(w * 0.41, h * 0.21);
    final sunRayPaint = Paint()
      ..color = const Color(0xFFFFDC5D)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final angle = (i * 2 * math.pi) / 10;
      final r1 = 17.0;
      final r2 = i.isEven ? 24.5 : 21.5;
      canvas.drawLine(
        Offset(
          sunCenter.dx + math.cos(angle) * r1,
          sunCenter.dy + math.sin(angle) * r1,
        ),
        Offset(
          sunCenter.dx + math.cos(angle) * r2,
          sunCenter.dy + math.sin(angle) * r2,
        ),
        sunRayPaint,
      );
    }
    canvas.drawCircle(sunCenter, 13.5, Paint()..color = const Color(0xFFFFC93C));
    canvas.drawCircle(
      sunCenter.translate(-3, -3),
      6.0,
      Paint()..color = const Color(0xFFFFEA8A).withValues(alpha: 0.7),
    );

    // 6. Stylized Crescent Moon (floating upper right-center)
    final moonCenter = Offset(w * 0.59, h * 0.22);
    canvas.save();
    canvas.translate(moonCenter.dx, moonCenter.dy);
    canvas.rotate(-0.35);
    final outerMoon = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: 15.5));
    final innerCut = Path()
      ..addOval(Rect.fromCircle(center: const Offset(6.5, -3.5), radius: 13.0));
    final crescent = Path.combine(PathOperation.difference, outerMoon, innerCut);
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFE599));
    canvas.restore();

    // 7. Mini floating shift badge cards flanking the book
    _drawMiniFloatingCard(
      canvas,
      Offset(w * 0.11, h * 0.53),
      -0.14,
      const Color(0xFFFF5C72),
    );
    _drawMiniFloatingCard(
      canvas,
      Offset(w * 0.89, h * 0.49),
      0.16,
      const Color(0xFF6C8CFF),
    );

    // 8. Sparkling four-point stars
    _drawSparkle(canvas, Offset(w * 0.26, h * 0.19), 7.5, const Color(0xFFFFF3B0));
    _drawSparkle(canvas, Offset(w * 0.73, h * 0.17), 8.5, Colors.white);
    _drawSparkle(canvas, Offset(w * 0.51, h * 0.11), 5.0, Colors.white.withValues(alpha: 0.85));
    _drawSparkle(canvas, Offset(w * 0.19, h * 0.70), 5.5, const Color(0xFFFFD86B));
    _drawSparkle(canvas, Offset(w * 0.81, h * 0.68), 6.0, Colors.white.withValues(alpha: 0.90));
  }

  void _drawPill(Canvas canvas, Rect rect, Color color) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4.5)),
      Paint()..color = color,
    );
  }

  void _drawCloud(Canvas canvas, Offset center, double scale, Color color) {
    final paint = Paint()..color = color;
    canvas.drawCircle(center.translate(-scale * 0.55, scale * 0.1), scale * 0.36, paint);
    canvas.drawCircle(center.translate(0, -scale * 0.12), scale * 0.46, paint);
    canvas.drawCircle(center.translate(scale * 0.55, scale * 0.12), scale * 0.34, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center.translate(0, scale * 0.25), width: scale * 1.45, height: scale * 0.42),
        Radius.circular(scale * 0.21),
      ),
      paint,
    );
  }

  void _drawMiniFloatingCard(
    Canvas canvas,
    Offset center,
    double angle,
    Color accent,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 32, height: 38),
      const Radius.circular(9),
    );
    canvas.drawRRect(
      cardRect.shift(const Offset(0, 4)),
      Paint()..color = const Color(0xFF0A396F).withValues(alpha: 0.26),
    );
    canvas.drawRRect(cardRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -12, 20, 8),
        const Radius.circular(4),
      ),
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, 0, 14, 4),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFCBDAF0),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, 8, 20, 4),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFE0EAFA),
    );
    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
