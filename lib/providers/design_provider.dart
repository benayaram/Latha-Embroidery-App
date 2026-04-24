import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/embroidery_parser.dart'; // Add this

// The currently selected file
final selectedFileProvider = StateProvider<File?>((ref) => null);

// The parsed pattern of the selected file
final embroideryPatternProvider =
    FutureProvider.autoDispose<EmbroideryPattern?>((ref) async {
      final file = ref.watch(selectedFileProvider);
      if (file == null) return null;

      try {
        final bytes = await file.readAsBytes();
        // Use helper to support PES/DST
        return await parseEmbroideryFile(file.path, bytes);
      } catch (e) {
        debugPrint('Failed to parse file: $e');
        return null;
      }
    });

// Map of colorIndex -> Color.
final paletteProvider =
    StateNotifierProvider.autoDispose<PaletteNotifier, Map<int, Color>>((ref) {
      return PaletteNotifier();
    });

class PaletteNotifier extends StateNotifier<Map<int, Color>> {
  PaletteNotifier() : super({});

  void setColor(int index, Color color) {
    state = {...state, index: color};
  }

  void reset() {
    state = {};
  }
}
