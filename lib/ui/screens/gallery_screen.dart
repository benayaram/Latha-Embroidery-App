import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/file_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/design_provider.dart';
import '../widgets/embroidery_painter.dart';
import '../../core/utils/embroidery_parser.dart';
import 'viewer_screen.dart';

class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPath = ref.watch(currentPathProvider);
    final filesAsync = ref.watch(fileListProvider);
    final settings = ref.watch(settingsProvider);
    final rootPath = ref.watch(rootFolderProvider);

    // Handle initial load sync
    if (currentPath == null && rootPath != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(currentPathProvider.notifier).state = rootPath;
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          currentPath != null
              ? currentPath.split(Platform.pathSeparator).last
              : 'Gallery',
        ),
        actions: [
          IconButton(
            icon: Icon(
              settings.isLargeGrid ? Icons.grid_view : Icons.view_module,
            ),
            onPressed: () =>
                ref.read(settingsProvider.notifier).toggleGridSize(),
            tooltip: 'Toggle Grid Size',
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            onPressed: () {
              ref.read(rootFolderProvider.notifier).setPath('');
            },
            tooltip: 'Change Root Folder',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(40),
          child: BreadcrumbsBar(
            rootPath: rootPath ?? '',
            currentPath: currentPath ?? '',
            onPathTap: (path) {
              ref.read(currentPathProvider.notifier).state = path;
            },
          ),
        ),
      ),
      body: PopScope(
        canPop:
            currentPath == null || rootPath == null || currentPath == rootPath,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (currentPath != null && rootPath != null) {
            final parent = Directory(currentPath).parent.path;
            if (parent.startsWith(rootPath)) {
              ref.read(currentPathProvider.notifier).state = parent;
            }
          }
        },
        child: filesAsync.when(
          data: (files) {
            if (files.isEmpty) {
              return const Center(child: Text('Folder is empty.'));
            }

            return GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: settings.isLargeGrid ? 2 : 4,
                childAspectRatio: 1.0,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: files.length,
              itemBuilder: (context, index) {
                final entity = files[index];
                final segments = entity.uri.pathSegments
                    .where((s) => s.isNotEmpty)
                    .toList();
                final fileName = segments.isNotEmpty
                    ? segments.last
                    : entity.path.split(Platform.pathSeparator).last;

                if (entity is Directory) {
                  return InkWell(
                    onTap: () {
                      ref.read(currentPathProvider.notifier).state =
                          entity.path;
                    },
                    child: Card(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.folder,
                            size: 48,
                            color: Colors.amber,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(4.0),
                            child: Text(
                              fileName,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return InkWell(
                  onTap: () {
                    ref.read(selectedFileProvider.notifier).state = entity;
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ViewerScreen()),
                    );
                  },
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Expanded(child: DesignThumbnail(file: entity as File)),
                        Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Text(
                            fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.orange),
                const SizedBox(height: 16),
                Text(
                  'Could not load files.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text('$err', textAlign: TextAlign.center),
                ),
                ElevatedButton(
                  onPressed: () {
                    ref.read(rootFolderProvider.notifier).setPath('');
                  },
                  child: const Text('Change Folder'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BreadcrumbsBar extends StatelessWidget {
  final String rootPath;
  final String currentPath;
  final Function(String) onPathTap;

  const BreadcrumbsBar({
    super.key,
    required this.rootPath,
    required this.currentPath,
    required this.onPathTap,
  });

  @override
  Widget build(BuildContext context) {
    if (currentPath.isEmpty) return const SizedBox.shrink();

    // Calculate relative path segments
    // e.g. root: /a/b, current: /a/b/c/d -> [Home, c, d]
    List<String> segments = [];

    // Safety check
    if (!currentPath.startsWith(rootPath)) {
      return Container(
        height: 40,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text('External Location'),
      );
    }

    String relative = currentPath.substring(rootPath.length);
    if (relative.startsWith(Platform.pathSeparator)) {
      relative = relative.substring(1);
    }

    if (relative.isEmpty) {
      segments = ['Home'];
    } else {
      segments = ['Home', ...relative.split(Platform.pathSeparator)];
    }

    return Container(
      height: 40,
      color: Theme.of(context).colorScheme.surface,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: segments.length,
        separatorBuilder: (_, __) =>
            const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
        itemBuilder: (context, index) {
          final isLast = index == segments.length - 1;
          final segmentName = segments[index];

          return InkWell(
            onTap: isLast
                ? null
                : () {
                    // Reconstruct path
                    if (index == 0) {
                      onPathTap(rootPath);
                    } else {
                      // root + / + segment1 + / + segment2 ...
                      // Actually simpler: we can just walk up from current or rebuild.
                      // Rebuilding:
                      String newPath = rootPath;
                      for (int i = 1; i <= index; i++) {
                        newPath =
                            '$newPath${Platform.pathSeparator}${segments[i]}';
                      }
                      onPathTap(newPath);
                    }
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text(
                  segmentName,
                  style: TextStyle(
                    fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
                    color: isLast
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class DesignThumbnail extends StatelessWidget {
  final File file;

  const DesignThumbnail({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _parseThumbnail(file),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return const Icon(Icons.broken_image, color: Colors.grey);
        }

        return FittedBox(
          fit: BoxFit.contain,
          child: CustomPaint(
            size: snapshot.data!.size,
            painter: EmbroideryPainter(
              pattern: snapshot.data!,
              scale: 1.0,
              isRealistic: true, // Realistic look for thumbnails
              strokeWidthFactor: 3.0, // Thicker threads for visibility
            ),
          ),
        );
      },
    );
  }

  Future<EmbroideryPattern?> _parseThumbnail(File file) async {
    final bytes = await file.readAsBytes();
    return parseEmbroideryFile(file.path, bytes);
  }
}
