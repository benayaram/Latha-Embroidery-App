import 'dart:typed_data';
import 'dart:ui';
import 'embroidery_parser.dart';

class PesParser {
  // PEC Encoding constants
  static const int mask7Bit = 0x80;
  // PEC colors (standard Brother palette)
  static const List<Color> pecColors = [
    Color(0xFF000000), // Unknown
    Color(0xFF0050A0), // Prussian Blue
    Color(0xFF00A050), // Blue
    Color(0xFF50A0A0), // Teal Green
    Color(0xFFA00050), // Cornflower Blue
    Color(0xFFA050A0), // Red
    Color(0xFFA0A050), // Reddish Brown
    Color(0xFFA0A0A0), // Magenta
    Color(0xFF000000), // Gunmetal Gray
    Color(0xFF800000), // Navy Blue
    Color(0xFF008000), // Dark Olive
    Color(0xFF808000), // Dark Green
    Color(0xFF000080), // Deep Green
    Color(0xFF800080), // Dark Gray
    Color(0xFF008080), // Deep Gold
    Color(0xFF808080), // Dark Brown
    Color(0xFFC0C0C0), // Olive Green
    Color(0xFF0000FF), // White
    Color(0xFF00FF00), // Gray
    Color(0xFF00FFFF), // Warm Gray
    Color(0xFFFF0000), // Dark Gray
    Color(0xFFFF00FF), // Light Gray
    Color(0xFFFFFF00), // Medium Gray
    Color(0xFFFFFFFF), // Orange
    Color(0xFF000000), // Pink
    Color(0xFF000000), // Deep Pink
    Color(0xFF000000), // Orange Red
    Color(0xFF000000), // Purple
    Color(0xFF000000), // Light Purple
    Color(0xFF000000), // Orchid
    Color(0xFF000000), // Cream Brown
    Color(0xFF000000), // Beige
    Color(0xFF000000), // Flax
    Color(0xFF000000), // Cream Yellow
    Color(0xFF000000), // Yellow
    Color(0xFF000000), // Maize
    Color(0xFF000000), // Tangerine
    Color(0xFF000000), // Russet Brown
    Color(0xFF000000), // Fresh Green
    Color(0xFF000000), // Meadow Green
    Color(0xFF000000), // Emerald Green
    Color(0xFF000000), // Light Olive
    Color(0xFF000000), // Cornflower Blue
    Color(0xFF000000), // Clay Brown
    Color(0xFF000000), // Old Rose
    Color(0xFF000000), // Magenta
    Color(0xFF000000), // Dark Fuchsia
    Color(0xFF000000), // Deep Violet
    Color(0xFF000000), // Slate Blue
    Color(0xFF000000), // Light Blue
    Color(0xFF000000), // Serulean Blue
    Color(0xFF000000), // Light Cyan
    Color(0xFF000000), // Teal Green
    Color(0xFF000000), // Deep Gold
    Color(0xFF000000), // Linen
    Color(0xFF000000), // Light Pink
    Color(0xFF000000), // Deep Rose
    Color(0xFF000000), // Carmine
    Color(0xFF000000), // Vermilion
    Color(0xFF000000), // Reddish Orange
    Color(0xFF000000), // Salmon Pink
    Color(0xFF000000), // Deep Pink
    Color(0xFF000000), // Lilac
    Color(0xFF000000), // Lavender
    Color(0xFF000000), // Sky Blue
    Color(0xFF000000), // Pale Blue
    Color(0xFF000000), // Pale Pink
    Color(0xFF000000), // Solferino
  ];

  EmbroideryPattern parse(Uint8List bytes, String name) {
    // 1. Validate PES Header
    String signature = String.fromCharCodes(bytes.sublist(0, 4));
    if (signature != "#PES") {
      throw Exception("Invalid PES signature: $signature");
    }

    // 2. Read Offset to PEC block (at 0x08)
    int pecOffset = _readInt32(bytes, 8);

    // Safety check
    if (pecOffset <= 0 || pecOffset >= bytes.length) {
      throw Exception("Invalid PEC offset: $pecOffset");
    }

    // 3. Parse PEC Block
    return _parsePecBlock(bytes, pecOffset, name);
  }

  EmbroideryPattern _parsePecBlock(Uint8List bytes, int offset, String name) {
    // PEC Header signature at offset: "PEC000" or "PEC001"

    // Read Color Info
    // 0x30 from PEC start (48 dec): Number of colors (1 byte)
    // 0x31 from PEC start (49 dec): Color indices (numberOfColors bytes)
    int numColors = bytes[offset + 48];
    List<int> colorIndices = [];
    for (int i = 0; i < numColors; i++) {
      colorIndices.add(bytes[offset + 49 + i]);
    }

    // Stitch Data starts after graphics.
    // Offset to stitch data = 532 (0x214) from PEC start
    int stitchStart = offset + 532;

    List<Stitch> stitches = [];
    int x = 0;
    int y = 0;
    int colorIndex = 0;

    int i = stitchStart;

    while (i < bytes.length) {
      int val1 = bytes[i] & 0xFF;
      i++;

      if (val1 == 0xFF) {
        // End of stitches
        break;
      }

      int deltaX = 0;
      int deltaY = 0;
      bool isColorChange = false;

      if (val1 == 0xFE && (i + 1 < bytes.length)) {
        // Command 0xFE XX
        int val2 = bytes[i] & 0xFF;
        i++;

        if (val2 == 0xB0) {
          isColorChange = true;
          colorIndex++;
        }
      } else {
        // Decode Coordinates
        // Delta X
        if ((val1 & 0x80) == 0) {
          deltaX = (val1 > 63) ? val1 - 128 : val1;
          // Read Delta Y next
          if (i >= bytes.length) break;
          int val2 = bytes[i] & 0xFF;
          i++;

          if ((val2 & 0x80) == 0) {
            deltaY = (val2 > 63) ? val2 - 128 : val2;
          } else {
            // Long Y
            if (i >= bytes.length) break;
            int val3 = bytes[i] & 0xFF;
            i++;
            int mixed = ((val2 & 0x7F) << 8) | val3;
            deltaY = (mixed > 2047) ? mixed - 4096 : mixed; // Signed 12-bit
          }
        } else {
          // Long X
          if (i >= bytes.length) break;
          int val2 = bytes[i] & 0xFF;
          i++;
          int mixed = ((val1 & 0x7F) << 8) | val2;
          deltaX = (mixed > 2047) ? mixed - 4096 : mixed;

          // Read Y
          if (i >= bytes.length) break;
          int val3 = bytes[i] & 0xFF;
          i++;
          if ((val3 & 0x80) == 0) {
            deltaY = (val3 > 63) ? val3 - 128 : val3;
          } else {
            if (i >= bytes.length) break;
            int val4 = bytes[i] & 0xFF;
            i++;
            int mixedY = ((val3 & 0x7F) << 8) | val4;
            deltaY = (mixedY > 2047) ? mixedY - 4096 : mixedY;
          }
        }
      }

      if (isColorChange) {
        // No movement, just stop/color change
        final lastX = stitches.isNotEmpty ? stitches.last.x : 0.0;
        final lastY = stitches.isNotEmpty ? stitches.last.y : 0.0;
        stitches.add(
          Stitch(
            x: lastX,
            y: lastY,
            type: StitchType.stop,
            colorIndex: colorIndex,
          ),
        );
      } else {
        x += deltaX;
        y += deltaY;

        // Add stitch
        stitches.add(
          Stitch(
            x: x.toDouble(),
            y: y.toDouble(),
            type: StitchType.normal,
            colorIndex: colorIndex,
          ),
        );
      }
    } // end while

    double width = _calculateWidth(stitches);
    double height = _calculateHeight(stitches);

    // Map indices to Colors
    List<Color> defaultColors = [];
    for (int idx in colorIndices) {
      if (idx < pecColors.length) {
        defaultColors.add(pecColors[idx]);
      } else {
        defaultColors.add(const Color(0xFF000000)); // Fallback
      }
    }

    return EmbroideryPattern(
      name: name,
      stitches: stitches,
      size: Size(width, height),
      width: width,
      height: height,
      colorCount: colorIndex + 1,
      defaultColors: defaultColors,
      center: Offset(
        stitches.isEmpty ? 0 : stitches.first.x + width / 2, // Approx
        stitches.isEmpty ? 0 : stitches.first.y + height / 2,
      ), // Rough center for now, or Calculate correct bbox center
    );
  }

  int _readInt32(Uint8List bytes, int offset) {
    return bytes[offset] |
        (bytes[offset + 1] << 8) |
        (bytes[offset + 2] << 16) |
        (bytes[offset + 3] << 24);
  }

  double _calculateWidth(List<Stitch> stitches) {
    if (stitches.isEmpty) return 0;
    double minX = stitches.first.x;
    double maxX = stitches.first.x;
    for (var s in stitches) {
      if (s.x < minX) minX = s.x;
      if (s.x > maxX) maxX = s.x;
    }
    return (maxX - minX).abs();
  }

  double _calculateHeight(List<Stitch> stitches) {
    if (stitches.isEmpty) return 0;
    double minY = stitches.first.y;
    double maxY = stitches.first.y;
    for (var s in stitches) {
      if (s.y < minY) minY = s.y;
      if (s.y > maxY) maxY = s.y;
    }
    return (maxY - minY).abs();
  }
}
