import 'package:flutter/material.dart';

class GridPainter extends CustomPainter {
  final double scale;
  final bool showGrid;

  GridPainter({required this.scale, required this.showGrid});

  @override
  void paint(Canvas canvas, Size size) {
    if (!showGrid) return;

    // CENTER THE CANVAS: (0,0) becomes the center of the screen
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);

    // Grid Configuration
    const double stepSize = 100.0; // 100 DST units = 10mm
    final double gridWidth = size.width / scale;
    final double gridHeight = size.height / scale;

    // Define Paints
    final Paint thinLine = Paint()
      ..color = Colors.black
          .withValues(alpha: 0.15) // Light grey
      ..strokeWidth =
          1.0 /
          scale // Keep crisp when zoomed
      ..style = PaintingStyle.stroke;

    final Paint axisLine = Paint()
      ..color = Colors.black
          .withValues(alpha: 0.5) // Darker for center
      ..strokeWidth = 2.0 / scale
      ..style = PaintingStyle.stroke;

    // Calculate how many lines to draw based on current visible area
    // (This optimization prevents drawing lines off-screen)
    int countX = (gridWidth / 2 / stepSize).ceil();
    int countY = (gridHeight / 2 / stepSize).ceil();

    // Draw Vertical Lines
    for (int i = -countX; i <= countX; i++) {
      double x = i * stepSize;
      canvas.drawLine(
        Offset(x, -gridHeight / 2),
        Offset(x, gridHeight / 2),
        i == 0 ? axisLine : thinLine, // Make center line darker
      );
    }

    // Draw Horizontal Lines
    for (int i = -countY; i <= countY; i++) {
      double y = i * stepSize;
      canvas.drawLine(
        Offset(-gridWidth / 2, y),
        Offset(gridWidth / 2, y),
        i == 0 ? axisLine : thinLine, // Make center line darker
      );
    }
  }

  @override
  bool shouldRepaint(covariant GridPainter oldDelegate) {
    return oldDelegate.scale != scale || oldDelegate.showGrid != showGrid;
  }
}
