import 'package:flutter/material.dart';

class ClothPainter extends CustomPainter {
  final Color color;

  ClothPainter({this.color = const Color(0xFFE0E0E0)});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Fill base color
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = color,
    );

    // 2. Draw Texture (Crosshatch)
    final paint = Paint()
      ..color = Colors.black
          .withValues(alpha: 0.03) // Very subtle
      ..strokeWidth = 1.0;

    const double spacing = 4.0;

    // Diagonals /
    for (double x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }

    // Diagonals \
    for (double x = 0; x < size.width + size.height; x += spacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x - size.height, size.height),
        paint,
      );
    }

    // Noise (Optional, adds grit)
    // Generating noise pixel by pixel is too slow on CPU.
    // We rely on the crosshatch for the "fabric" feel.
  }

  @override
  bool shouldRepaint(covariant ClothPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
