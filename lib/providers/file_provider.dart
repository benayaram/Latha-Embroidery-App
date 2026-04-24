import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Provider to hold the current root directory path (persisted)
final rootFolderProvider = StateNotifierProvider<RootFolderNotifier, String?>((
  ref,
) {
  return RootFolderNotifier();
});

class RootFolderNotifier extends StateNotifier<String?> {
  RootFolderNotifier() : super(null) {
    _loadSavedPath();
  }

  Future<void> _loadSavedPath() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString('embroidery_root_path');
  }

  Future<void> setPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('embroidery_root_path', path);
    state = path;
  }
}

// Provider to hold the current navigation path (defaults to root)
final currentPathProvider = StateProvider<String?>((ref) {
  return ref.watch(rootFolderProvider);
});

// Provider to scan files in the *current* folder (non-recursive)
final fileListProvider = FutureProvider.autoDispose<List<FileSystemEntity>>((
  ref,
) async {
  final currentPath = ref.watch(currentPathProvider);
  if (currentPath == null) return [];

  // If permission not granted yet (should be covered by onboarding, but check)
  if (!await Permission.manageExternalStorage.isGranted) {
    if (!await Permission.storage.isGranted) return [];
  }

  // Refreshes when currentPath changes
  final dir = Directory(currentPath);
  if (!await dir.exists()) return [];

  final List<FileSystemEntity> entities = [];
  try {
    // Non-recursive scan to show folders and files
    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (entity is Directory) {
        // Filter out hidden folders if needed
        if (!entity.path.split(Platform.pathSeparator).last.startsWith('.')) {
          entities.add(entity);
        }
      } else if (entity is File) {
        final ext = entity.path.toLowerCase();
        if (ext.endsWith('.dst') ||
            ext.endsWith('.pes') ||
            ext.endsWith('.jef')) {
          entities.add(entity);
        }
      }
    }
  } catch (e) {
    debugPrint('Error scanning files: $e');
  }

  // Sort: Folders first, then files. Alphabetical.
  entities.sort((a, b) {
    if (a is Directory && b is File) return -1;
    if (a is File && b is Directory) return 1;
    return a.path.compareTo(b.path);
  });

  return entities;
});
