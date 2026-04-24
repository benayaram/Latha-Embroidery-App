import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/utils/embroidery_parser.dart';

class EmbroideryPainter extends CustomPainter {
  final EmbroideryPattern pattern;
  final double scale;
  final Offset offset;
  final Map<int, Color>? customPalette;
  final Color? backgroundColor;
  final int? stitchLimit;
  final Size? hoopSize; // Size in pattern units (0.1mm)

  EmbroideryPainter({
    required this.pattern,
    this.scale = 1.0,
    this.offset = Offset.zero,
    this.customPalette,
    this.backgroundColor,
    this.stitchLimit,
    this.hoopSize,
    this.isRealistic = false,
    this.strokeWidthFactor = 1.0,
  });

  final bool isRealistic;
  final double strokeWidthFactor;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw Background
    if (backgroundColor != null) {
      canvas.drawColor(backgroundColor!, BlendMode.srcOver);
    }

    // 2. Draw Grid (Removed, handled by GridPainter)

    if (pattern.stitches.isEmpty) return;

    // The initial 'paint' object is not used for drawing segments directly
    // when realistic mode is enabled or for the standard flat rendering
    // within the loop, as new Paint objects are created there.
    // It might be used for other drawing operations if added later.
    final paint = Paint()
      ..strokeWidth = 1.0 / scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 3. Setup Transform
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale, scale);
    canvas.translate(offset.dx, offset.dy);

    // Apply negative center offset
    canvas.translate(-pattern.center.dx, -pattern.center.dy);

    // Draw Hoop if present
    if (hoopSize != null) {
      final hoopPaint = Paint()
        ..color = Colors.grey.withAlpha(100)
        ..style = PaintingStyle.stroke
        ..strokeWidth =
            20.0 / scale; // Constant visual width ideally, or scaled?
      // If we want it to look like a physical object, it scales.

      // Centered at design center (0,0 relative to pattern)
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: hoopSize!.width,
          height: hoopSize!.height,
        ),
        hoopPaint,
      );

      // Inner thin line
      hoopPaint
        ..color = Colors.grey.withAlpha(200)
        ..strokeWidth = 2.0 / scale;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: hoopSize!.width,
          height: hoopSize!.height,
        ),
        hoopPaint,
      );
    }

    // 4. Generate Random Palette
    final randomPalette = _generateRandomPalette(
      pattern.colorCount,
      pattern.name,
    );

    // 5. Group and Draw with Limit
    List<List<Stitch>> sections = [];
    List<Stitch> currentSection = [];
    int currentColorIndex = -1;

    int maxStitches = stitchLimit ?? pattern.stitches.length;
    if (maxStitches > pattern.stitches.length) {
      maxStitches = pattern.stitches.length;
    }

    for (int i = 0; i < maxStitches; i++) {
      final stitch = pattern.stitches[i];
      bool isJump = stitch.type == StitchType.jump;
      bool isStop = stitch.type == StitchType.stop;

      if (isStop ||
          (stitch.colorIndex != currentColorIndex && currentColorIndex != -1)) {
        if (currentSection.isNotEmpty) {
          sections.add(List.from(currentSection));
          currentSection = [];
        }
        currentColorIndex = stitch.colorIndex;
      }

      if (!isJump) {
        currentSection.add(stitch);
      } else {
        if (currentSection.isNotEmpty) {
          sections.add(List.from(currentSection));
          currentSection = [];
        }
      }
    }
    if (currentSection.isNotEmpty) sections.add(currentSection);

    // Draw Sections
    for (var section in sections) {
      if (section.isEmpty) continue;

      int colorIdx = section.first.colorIndex;

      Color color;
      if (customPalette != null && customPalette!.containsKey(colorIdx)) {
        color = customPalette![colorIdx]!;
      } else {
        if (pattern.defaultColors != null &&
            colorIdx < pattern.defaultColors!.length) {
          color = pattern.defaultColors![colorIdx];
        } else {
          color = randomPalette[colorIdx % randomPalette.length];
        }
      }

      Path segment = Path();
      segment.moveTo(section.first.x, section.first.y);
      for (int i = 1; i < section.length; i++) {
        segment.lineTo(section[i].x, section[i].y);
      }

      if (isRealistic) {
        // 1. Shadow (Depth)
        final shadowPaint = Paint()
          ..color = Colors.black.withValues(alpha: 0.3)
          ..strokeWidth = 2.0 * scale * strokeWidthFactor
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1);
        canvas.drawPath(
          segment.shift(Offset(1 * scale, 1 * scale)),
          shadowPaint,
        );

        // 2. Base (Thicker)
        final basePaint = Paint()
          ..color = color
          ..strokeWidth =
              2.5 *
              scale *
              strokeWidthFactor // Thicker for volume
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(segment, basePaint);

        // 3. Highlight (Sheen)
        final highlightPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.3)
          ..strokeWidth = 1.0 * scale * strokeWidthFactor
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(
          segment.shift(Offset(-0.5 * scale, -0.5 * scale)),
          highlightPaint,
        );
      } else {
        paint.color = color;
        paint.strokeWidth = (1.5 * scale * strokeWidthFactor);
        canvas.drawPath(segment, paint);
      }
    }

    // Draw Needle Position if animating
    if (maxStitches > 0 && maxStitches < pattern.stitches.length) {
      final lastStitch = pattern.stitches[maxStitches - 1];
      final needlePaint = Paint()
        ..color = Colors.red
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(lastStitch.x, lastStitch.y),
        4.0 / scale,
        needlePaint,
      );
    }
  }

  List<Color> _generateRandomPalette(int count, String seedKey) {
    final List<Color> baseColors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.amber,
      Colors.cyan,
      Colors.indigo,
      Colors.lime,
      Colors.deepOrange,
    ];

    final random = Random(seedKey.hashCode);
    List<Color> palette = [];
    for (int i = 0; i < max(count, 12); i++) {
      palette.add(baseColors[random.nextInt(baseColors.length)]);
    }
    return palette;
  }

  @override
  bool shouldRepaint(covariant EmbroideryPainter oldDelegate) {
    return oldDelegate.pattern != pattern ||
        oldDelegate.scale != scale ||
        oldDelegate.offset != offset ||
        oldDelegate.customPalette != customPalette ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.stitchLimit != stitchLimit ||
        oldDelegate.hoopSize != hoopSize ||
        oldDelegate.isRealistic != isRealistic;
  }
}
