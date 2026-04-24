import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'pes_parser.dart';

/// Represents a single stitch or command in the embroidery file.
class Stitch {
  final double x;
  final double y;
  final StitchType type;
  final int colorIndex;

  const Stitch({
    required this.x,
    required this.y,
    required this.type,
    this.colorIndex = 0,
  });
}

enum StitchType { normal, jump, stop, end }

/// Represents the parsed embroidery pattern.
class EmbroideryPattern {
  final String name;
  final List<Stitch> stitches;
  final Size size;
  final int colorCount;
  final double width;
  final double height;
  final Offset center;

  const EmbroideryPattern({
    required this.name,
    required this.stitches,
    required this.size,
    required this.colorCount,
    required this.width,
    required this.height,
    this.center = Offset.zero,
    this.defaultColors,
  });

  final List<Color>? defaultColors;
}

class _ParseArgs {
  final Uint8List bytes;
  final String fileName;
  final String ext;

  _ParseArgs(this.bytes, this.fileName, {this.ext = 'dst'});
}

/// Helper function to parse file based on extension
Future<EmbroideryPattern?> parseEmbroideryFile(
  String path,
  Uint8List bytes,
) async {
  final name = path.split('/').last;
  final ext = name.split('.').last.toLowerCase();

  return compute(_parseIsolate, _ParseArgs(bytes, name, ext: ext));
}

Future<EmbroideryPattern> _parseIsolate(_ParseArgs args) async {
  if (args.ext == 'pes') {
    return PesParser().parse(args.bytes, args.fileName);
  }
  return DstParser._parseDst(args.bytes, args.fileName);
}

/// Parser for .DST (Tajima) embroidery files.
class DstParser {
  // Only accessed via _parseIsolate or internal calls
  static EmbroideryPattern _parseDst(Uint8List bytes, String fileName) {
    if (bytes.length < 512) {
      throw Exception('Invalid DST file: File too small');
    }

    List<Stitch> stitches = [];
    double currentX = 0;
    double currentY = 0;
    double minX = 0;
    double maxX = 0;
    double minY = 0;
    double maxY = 0;

    int i = 512;
    int colorChangeCount = 0;

    while (i + 2 < bytes.length) {
      int b1 = bytes[i];
      int b2 = bytes[i + 1];
      int b3 = bytes[i + 2];
      i += 3;

      int dx = 0;
      int dy = 0;

      if ((b1 & 0x01) != 0) dx += 1;
      if ((b1 & 0x02) != 0) dx -= 1;
      if ((b1 & 0x04) != 0) dx += 9;
      if ((b1 & 0x08) != 0) dx -= 9;
      if ((b1 & 0x10) != 0) dy -= 9;
      if ((b1 & 0x20) != 0) dy += 9;
      if ((b1 & 0x40) != 0) dy -= 1;
      if ((b1 & 0x80) != 0) dy += 1;

      if ((b2 & 0x01) != 0) dx += 3;
      if ((b2 & 0x02) != 0) dx -= 3;
      if ((b2 & 0x04) != 0) dx += 27;
      if ((b2 & 0x08) != 0) dx -= 27;
      if ((b2 & 0x10) != 0) dy -= 27;
      if ((b2 & 0x20) != 0) dy += 27;
      if ((b2 & 0x40) != 0) dy -= 3;
      if ((b2 & 0x80) != 0) dy += 3;

      if ((b3 & 0x04) != 0) dx += 81;
      if ((b3 & 0x08) != 0) dx -= 81;
      if ((b3 & 0x10) != 0) dy -= 81;
      if ((b3 & 0x20) != 0) dy += 81;

      bool jump = (b3 & 0x80) != 0;
      bool colorChange = (b3 & 0x40) != 0;
      bool end = (b3 == 0xF3);

      if (colorChange) {
        colorChangeCount++;
      }

      currentX += dx;
      currentY -= dy; // Invert Y

      if (currentX < minX) minX = currentX;
      if (currentX > maxX) maxX = currentX;
      if (currentY < minY) minY = currentY;
      if (currentY > maxY) maxY = currentY;

      StitchType type = StitchType.normal;
      if (jump) type = StitchType.jump;
      if (colorChange) type = StitchType.stop;
      if (end) type = StitchType.end;

      stitches.add(
        Stitch(
          x: currentX,
          y: currentY,
          type: type,
          colorIndex: colorChangeCount,
        ),
      );

      if (end) break;
    }

    double width = maxX - minX;
    double height = maxY - minY;

    // Calculate Center
    Offset center = Offset(minX + width / 2, minY + height / 2);

    return EmbroideryPattern(
      name: fileName,
      stitches: stitches,
      size: Size(width, height),
      colorCount: colorChangeCount > 0 ? colorChangeCount : 1,
      width: width,
      height: height,
      center: center,
    );
  }
}
