import 'dart:async';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import '../../providers/design_provider.dart';
import '../widgets/embroidery_painter.dart';
import '../widgets/grid_painter.dart';
import '../widgets/cloth_painter.dart';

// State for options
final viewGridProvider = StateProvider.autoDispose<bool>((ref) => true);
final viewRealisticProvider =
    StateProvider.autoDispose<bool>((ref) => false);
final viewBackgroundProvider = StateProvider.autoDispose<Color>(
  (ref) => Colors.white,
);
final simulatorProgressProvider =
    StateProvider.autoDispose<double>((ref) => 1.0);
final isPlayingProvider =
    StateProvider.autoDispose<bool>((ref) => false);
final selectedHoopProvider =
    StateProvider.autoDispose<HoopSize?>((ref) => null);

class HoopSize {
  final String name;
  final double width;
  final double height;
  const HoopSize(this.name, this.width, this.height);

  static const List<HoopSize> all = [
    HoopSize('4x4 (100x100mm)', 100, 100),
    HoopSize('5x7 (130x180mm)', 130, 180),
    HoopSize('6x10 (160x260mm)', 160, 260),
    HoopSize('8x8 (200x200mm)', 200, 200),
    HoopSize('8x12 (200x300mm)', 200, 300),
  ];
}

class ViewerScreen extends ConsumerStatefulWidget {
  const ViewerScreen({super.key});

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  Timer? _animTimer;
  bool _isFirstLoad = true;

  // FIX 3a: Track whether export dialog is currently showing
  // so we never double-pop or pop after unmount
  bool _exportDialogVisible = false;

  @override
  void dispose() {
    _transformController.dispose();
    _animTimer?.cancel();
    super.dispose();
  }

  void _resetView(Size patternSize, Size screenSize) {
    if (patternSize.isEmpty || screenSize.isEmpty) return;
    const double margin = 40.0;
    final double scaleX = (screenSize.width - margin * 2) / patternSize.width;
    final double scaleY =
        (screenSize.height - margin * 2) / patternSize.height;
    final double scale = scaleX < scaleY ? scaleX : scaleY;
    _transformController.value.setIdentity();
    // ignore: deprecated_member_use
    _transformController.value.translate(
        screenSize.width / 2, screenSize.height / 2);
    // ignore: deprecated_member_use
    _transformController.value.scale(scale);
    // ignore: deprecated_member_use
    _transformController.value.translate(
        -screenSize.width / 2, -screenSize.height / 2);
  }

  void _togglePlay(int totalStitches) {
    final isPlaying = ref.read(isPlayingProvider);
    if (isPlaying) {
      ref.read(isPlayingProvider.notifier).state = false;
      _animTimer?.cancel();
    } else {
      ref.read(isPlayingProvider.notifier).state = true;
      const speed = 100;
      _animTimer = Timer.periodic(const Duration(milliseconds: 32), (timer) {
        double current = ref.read(simulatorProgressProvider);
        if (current >= 1.0) current = 0.0;
        double increment = speed / totalStitches;
        double newValue = current + increment;
        if (newValue >= 1.0) newValue = 1.0;
        ref.read(simulatorProgressProvider.notifier).state = newValue;
      });
    }
  }

  void _pickHoop(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Select Hoop'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              ref.read(selectedHoopProvider.notifier).state = null;
              Navigator.pop(context);
            },
            child: const Text('None'),
          ),
          ...HoopSize.all.map(
            (hoop) => SimpleDialogOption(
              onPressed: () {
                ref.read(selectedHoopProvider.notifier).state = hoop;
                Navigator.pop(context);
              },
              child: Text(hoop.name),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportToPng(BuildContext context, WidgetRef ref) async {
    final pattern = ref.read(embroideryPatternProvider).value;
    final isRealistic = ref.read(viewRealisticProvider);
    if (pattern == null) return;

    // FIX 3b: Capture the Navigator before any async gap so we can
    // safely pop the dialog even if the widget tree changes
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // Show loading dialog and track its visibility
    _exportDialogVisible = true;
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.pink),
                SizedBox(height: 16),
                Text('Generating Image...'),
              ],
            ),
          ),
        ),
      ),
    ).then((_) => _exportDialogVisible = false);

    try {
      // Render pattern to image
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      const double exportScale = 2.0;
      final width = pattern.width * exportScale;
      final height = pattern.height * exportScale;
      final double safeWidth = width < 100 ? 100 : width;
      final double safeHeight = height < 100 ? 100 : height;
      final size = Size(safeWidth, safeHeight);

      final painter = EmbroideryPainter(
        pattern: pattern,
        scale: exportScale,
        customPalette: ref.read(paletteProvider),
        backgroundColor: Colors.white,
        isRealistic: isRealistic,
        stitchLimit: pattern.stitches.length,
      );

      canvas.drawColor(Colors.white, ui.BlendMode.srcOver);
      painter.paint(canvas, size);

      // Watermark
      const watermarkText = 'Latha Embroidery Designs\nContact: 9698379410';
      final textPainter = TextPainter(
        text: TextSpan(
          text: watermarkText,
          style: TextStyle(
            color: Colors.black.withValues(alpha: 0.5),
            fontSize: 40,
            fontWeight: FontWeight.bold,
          ),
        ),
        textAlign: TextAlign.right,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout(maxWidth: size.width - 40);
      textPainter.paint(
        canvas,
        Offset(size.width - textPainter.width - 40,
            size.height - textPainter.height - 40),
      );

      final picture = recorder.endRecording();
      final image =
          await picture.toImage(safeWidth.toInt(), safeHeight.toInt());
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) throw Exception('Could not generate PNG data');

      // FIX 3c: Use getCacheDirectory instead of getTemporaryDirectory.
      // On Android 10+, getTemporaryDirectory returns a path that other
      // apps (including the share sheet) cannot read due to scoped storage.
      // getCacheDirectory + a FileProvider-registered path is required.
      // share_plus handles FileProvider automatically when given the cache dir.
      final Directory cacheDir = await getApplicationCacheDirectory();
      final fileName = '${pattern.name.replaceAll(RegExp(r'[^\w]'), '_')}_export.png';
      final file = File('${cacheDir.path}/$fileName');
      await file.writeAsBytes(byteData.buffer.asUint8List());

      // FIX 3d: Dismiss dialog using the captured navigator reference,
      // not context — avoids "context no longer valid" crash after async gaps
      if (_exportDialogVisible) {
        navigator.pop();
        _exportDialogVisible = false;
      }

      // FIX 3e: Wrap Share.shareXFiles in try/catch separately so a
      // share-sheet cancellation doesn't propagate as an error
      try {
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'image/png')],
          subject: pattern.name,
          text: 'Check out this design from Latha Embroidery!',
        );
      } catch (shareError) {
        // User dismissed share sheet — not a real error, ignore
        debugPrint('Share dismissed or failed: $shareError');
      }
    } catch (e) {
      // Dismiss dialog safely
      if (_exportDialogVisible) {
        try {
          navigator.pop();
        } catch (_) {}
        _exportDialogVisible = false;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to export: $e')),
      );
      debugPrint('Export error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final patternAsync = ref.watch(embroideryPatternProvider);
    final file = ref.watch(selectedFileProvider);
    final customPalette = ref.watch(paletteProvider);

    final showGrid = ref.watch(viewGridProvider);
    final isRealistic = ref.watch(viewRealisticProvider);
    final bgColor = ref.watch(viewBackgroundProvider);
    final progress = ref.watch(simulatorProgressProvider);
    final isPlaying = ref.watch(isPlayingProvider);
    final selectedHoop = ref.watch(selectedHoopProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          file != null ? file.uri.pathSegments.last : 'Design Viewer',
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.settings_display),
            onSelected: (value) {
              if (value == 'grid') {
                ref.read(viewGridProvider.notifier).state = !showGrid;
              } else if (value == 'preview') {
                ref.read(viewRealisticProvider.notifier).state = !isRealistic;
              } else if (value == 'bg') {
                _pickBackgroundColor(context, ref, bgColor);
              } else if (value == 'hoop') {
                _pickHoop(context, ref);
              } else if (value == 'export') {
                _exportToPng(context, ref);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'grid',
                child: Row(children: [
                  Icon(showGrid
                      ? Icons.check_box
                      : Icons.check_box_outline_blank),
                  const SizedBox(width: 8),
                  const Text('Show Grid'),
                ]),
              ),
              PopupMenuItem(
                value: 'preview',
                child: Row(children: [
                  Icon(isRealistic
                      ? Icons.visibility
                      : Icons.visibility_off),
                  const SizedBox(width: 8),
                  const Text('Realistic Preview'),
                ]),
              ),
              const PopupMenuItem(
                value: 'bg',
                child: Row(children: [
                  Icon(Icons.format_paint),
                  SizedBox(width: 8),
                  Text('Background Color'),
                ]),
              ),
              const PopupMenuItem(
                value: 'hoop',
                child: Row(children: [
                  Icon(Icons.crop_square),
                  SizedBox(width: 8),
                  Text('Hoop Overlay'),
                ]),
              ),
              const PopupMenuItem(
                value: 'export',
                child: Row(children: [
                  Icon(Icons.share),
                  SizedBox(width: 8),
                  Text('Share Image'),
                ]),
              ),
            ],
          ),
        ],
      ),
      body: patternAsync.when(
        data: (pattern) {
          if (pattern == null) {
            return const Center(child: Text('Could not parse design.'));
          }

          if (_isFirstLoad) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final size = MediaQuery.of(context).size;
              _resetView(pattern.size, size);
              setState(() => _isFirstLoad = false);
            });
          }

          final int totalStitches = pattern.stitches.length;
          final int stitchLimit = (totalStitches * progress).toInt();

          return Column(
            children: [
              Expanded(
                child: Container(
                  color: bgColor,
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    boundaryMargin: const EdgeInsets.all(50000),
                    minScale: 0.01,
                    maxScale: 20.0,
                    child: SizedBox(
                      width: 2000,
                      height: 2000,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (isRealistic)
                            CustomPaint(
                                painter: ClothPainter(color: bgColor)),
                          if (showGrid && !isRealistic)
                            CustomPaint(
                              painter:
                                  GridPainter(scale: 1.0, showGrid: true),
                            ),
                          CustomPaint(
                            painter: EmbroideryPainter(
                              pattern: pattern,
                              scale: 1.0,
                              customPalette: customPalette,
                              backgroundColor: null,
                              stitchLimit: stitchLimit,
                              hoopSize: selectedHoop != null
                                  ? Size(selectedHoop.width * 10,
                                      selectedHoop.height * 10)
                                  : null,
                              isRealistic: isRealistic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                color: Theme.of(context).colorScheme.surfaceContainer,
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(isPlaying
                              ? Icons.pause_circle
                              : Icons.play_circle_filled),
                          iconSize: 32,
                          color:
                              Theme.of(context).colorScheme.primary,
                          onPressed: () => _togglePlay(totalStitches),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Slider(
                            value: progress,
                            onChanged: (v) {
                              ref
                                  .read(simulatorProgressProvider
                                      .notifier)
                                  .state = v;
                              if (isPlaying) {
                                ref
                                    .read(isPlayingProvider.notifier)
                                    .state = false;
                                _animTimer?.cancel();
                              }
                            },
                          ),
                        ),
                        Text(
                          '${(progress * 100).toInt()}%',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: [
                        Text(
                          '$stitchLimit / $totalStitches stitches',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.info),
                              label: const Text('Details'),
                              onPressed: () =>
                                  _showInfo(context, pattern),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.palette),
                              label: const Text('Threads'),
                              onPressed: () => _showColors(
                                  context,
                                  ref,
                                  customPalette,
                                  pattern.colorCount,
                                  pattern),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (err, stack) =>
            Center(child: Text('Error: $err')),
      ),
    );
  }

  void _pickBackgroundColor(
      BuildContext context, WidgetRef ref, Color current) {
    final colors = [
      Colors.white,
      Colors.black,
      Colors.grey,
      Colors.blueGrey.shade100,
      Colors.amber.shade50,
      Colors.green.shade50,
      Colors.pink.shade50,
    ];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Background Color'),
        content: Wrap(
          spacing: 8,
          children: colors
              .map((c) => InkWell(
                    onTap: () {
                      ref.read(viewBackgroundProvider.notifier).state = c;
                      Navigator.pop(context);
                    },
                    child: CircleAvatar(
                      backgroundColor: c,
                      radius: 16,
                      child: current == c
                          ? const Icon(Icons.check, size: 16)
                          : null,
                    ),
                  ))
              .toList(),
        ),
      ),
    );
  }

  void _showInfo(BuildContext context, dynamic pattern) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Design Info',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.grid_on),
                title: Text(
                    '${pattern.width.toStringAsFixed(1)} x ${pattern.height.toStringAsFixed(1)} units'),
                subtitle: const Text('Dimensions'),
              ),
              ListTile(
                leading: const Icon(Icons.numbers),
                title: Text('${pattern.stitches.length} stitches'),
                subtitle: const Text('Total Stitch Count'),
              ),
              ListTile(
                leading: const Icon(Icons.palette),
                title: Text('${pattern.colorCount} colors'),
                subtitle: const Text('Color Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showColors(
    BuildContext context,
    WidgetRef ref,
    Map<int, Color> currentPalette,
    int colorCount,
    dynamic pattern,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Threads ($colorCount)',
                    style: Theme.of(context).textTheme.titleLarge),
                TextButton(
                  onPressed: () {
                    ref.read(paletteProvider.notifier).reset();
                    Navigator.pop(context);
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: colorCount,
                itemBuilder: (context, index) {
                  final color = currentPalette[index] ??
                      _getDeterministicColor(index, pattern.name);
                  return ListTile(
                    leading: CircleAvatar(backgroundColor: color),
                    title: Text('Thread Color ${index + 1}'),
                    trailing: const Icon(Icons.edit),
                    onTap: () {
                      Navigator.pop(context);
                      _pickColor(context, ref, index, color);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getDeterministicColor(int index, String seed) {
    final List<Color> baseColors = [
      Colors.red, Colors.blue, Colors.green, Colors.orange,
      Colors.purple, Colors.teal, Colors.pink, Colors.amber,
      Colors.cyan, Colors.indigo, Colors.lime, Colors.deepOrange,
    ];
    int hash = seed.hashCode ^ index;
    return baseColors[hash.abs() % baseColors.length];
  }

  void _pickColor(
      BuildContext context, WidgetRef ref, int colorIndex, Color currentColor) {
    showDialog(
      context: context,
      builder: (context) {
        final presets = [
          Colors.red, Colors.pink, Colors.purple, Colors.deepPurple,
          Colors.indigo, Colors.blue, Colors.lightBlue, Colors.cyan,
          Colors.teal, Colors.green, Colors.lightGreen, Colors.lime,
          Colors.yellow, Colors.amber, Colors.orange, Colors.deepOrange,
          Colors.brown, Colors.grey, Colors.blueGrey, Colors.black,
        ];
        return AlertDialog(
          title: Text('Select Color for Thread ${colorIndex + 1}'),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets
                .map((c) => InkWell(
                      onTap: () {
                        ref
                            .read(paletteProvider.notifier)
                            .setColor(colorIndex, c);
                        Navigator.pop(context);
                      },
                      child: CircleAvatar(backgroundColor: c),
                    ))
                .toList(),
          ),
        );
      },
    );
  }
}
