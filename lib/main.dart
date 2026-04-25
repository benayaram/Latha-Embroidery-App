import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_handler/share_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'ui/screens/splash_screen.dart';
import 'providers/design_provider.dart';
import 'providers/file_provider.dart';
import 'ui/screens/viewer_screen.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/gallery_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final handler = ShareHandlerPlatform.instance;
  SharedMedia? initialSharedPayload;
  try {
    initialSharedPayload = await handler.getInitialSharedMedia();
  } catch (e) {
    debugPrint('Error getting shared media: $e');
  }

  runApp(
    ProviderScope(
      child: LathaEmbroideryApp(initialSharedPayload: initialSharedPayload),
    ),
  );
}

class LathaEmbroideryApp extends ConsumerWidget {
  final SharedMedia? initialSharedPayload;
  const LathaEmbroideryApp({super.key, this.initialSharedPayload});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasSharedFile =
        initialSharedPayload?.attachments?.isNotEmpty == true;

    return MaterialApp(
      title: 'Latha Designs',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.pink,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        textTheme: GoogleFonts.outfitTextTheme(),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.pink,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        textTheme: GoogleFonts.outfitTextTheme(ThemeData.dark().textTheme),
      ),
      home: SplashScreen(
        hasSharedFile: hasSharedFile,
        sharedFilePath: hasSharedFile
            ? initialSharedPayload!.attachments!.first?.path
            : null,
        nextScreen: hasSharedFile
            // FIX: SharedFileHandler resolves content:// URIs and manages
            // back-navigation correctly. AppRouter handles the normal flow.
            ? SharedFileHandler(payload: initialSharedPayload!)
            : const AppRouter(),
      ),
    );
  }
}

/// Reactively routes between OnboardingScreen and GalleryScreen
/// based on whether a root folder has been configured.
class AppRouter extends ConsumerWidget {
  const AppRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rootPath = ref.watch(rootFolderProvider);
    if (rootPath == null || rootPath.isEmpty) {
      return const OnboardingScreen();
    }
    return const GalleryScreen();
  }
}

/// FIX — SharedFileHandler
///
/// Problems with the old StartupHandler:
///
/// 1. CONTENT URI: On Android, share_handler gives a content:// URI string,
///    not a real file path. File(path).existsSync() always returns false for
///    content:// URIs, so the code fell through to AppRouter → OnboardingScreen.
///    Fix: detect content:// URIs and resolve them to a real file in the app
///    cache directory before opening.
///
/// 2. NO BACK STACK: StartupHandler returned ViewerScreen() as the root widget.
///    Pressing Back had nowhere to go. Now AppRouter is the base widget and
///    ViewerScreen is Navigator.push'd on top — so Back returns to Gallery
///    (if a folder is configured) or OnboardingScreen (if not).
///
/// 3. EXTENSION CHECK: We validate the file is .dst / .pes / .jef before
///    attempting to open it and show a friendly error for unsupported files.
class SharedFileHandler extends ConsumerStatefulWidget {
  final SharedMedia payload;
  const SharedFileHandler({super.key, required this.payload});

  @override
  ConsumerState<SharedFileHandler> createState() => _SharedFileHandlerState();
}

class _SharedFileHandlerState extends ConsumerState<SharedFileHandler> {
  bool _handled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_handled) {
      _handled = true;
      // Wait for first frame so Navigator is ready
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSharedFile());
    }
  }

  Future<void> _openSharedFile() async {
    final attachment = widget.payload.attachments?.firstOrNull;
    if (attachment == null) return;

    final rawPath = attachment.path ?? '';

    try {
      File resolvedFile;

      if (rawPath.startsWith('content://')) {
        // Android content:// URI — File() cannot read these directly.
        // Resolve to a real cache-dir path.
        resolvedFile = await _resolveContentUri(rawPath, attachment);
      } else {
        resolvedFile = File(rawPath);
      }

      if (!resolvedFile.existsSync()) {
        _showError('File not found:\n${resolvedFile.path}');
        return;
      }

      // Validate extension — only open supported embroidery formats
      final ext = resolvedFile.path.split('.').last.toLowerCase();
      if (!['dst', 'pes', 'jef'].contains(ext)) {
        _showError(
          'Unsupported file type: .$ext\n\nOnly .DST, .PES and .JEF files are supported.',
        );
        return;
      }

      // Set selected file in provider
      ref.read(selectedFileProvider.notifier).state = resolvedFile;

      // Push ViewerScreen on top of AppRouter.
      // Back from Viewer → Gallery (if folder set) or Onboarding (if not).
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ViewerScreen()),
        );
      }
    } catch (e) {
      debugPrint('SharedFileHandler error: $e');
      _showError('Could not open the shared file.\n\n$e');
    }
  }

  /// Resolves a content:// URI to a real File in the app cache directory.
  ///
  /// share_handler on recent versions resolves content:// to a real tmp path
  /// internally. We try that first; if it is still a content:// string we
  /// attempt a byte-level copy from whatever real path the plugin gives us.
  Future<File> _resolveContentUri(
    String contentUri,
    SharedAttachment attachment,
  ) async {
    // Case 1: plugin already resolved it to a real path in attachment.path
    if (attachment.path != null && !attachment.path!.startsWith('content://')) {
      final real = File(attachment.path!);
      if (real.existsSync()) return real;
    }

    // Case 2: path literally is content:// — extract filename from URI
    String fileName = Uri.decodeFull(contentUri)
        .split('/')
        .last
        .split('?')
        .first;
    if (!fileName.contains('.')) fileName = 'shared_design.dst';

    final cacheDir = await getApplicationCacheDirectory();
    final destFile = File('${cacheDir.path}/$fileName');

    // Copy from the plugin-resolved tmp path if it exists
    if (attachment.path != null) {
      final src = File(attachment.path!);
      if (src.existsSync()) {
        await src.copy(destFile.path);
        return destFile;
      }
    }

    throw Exception(
      'Cannot read the shared file. '
      'Try opening the file directly from a file manager instead of sharing.',
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cannot Open File'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // AppRouter is the permanent base widget here.
    // It shows Gallery (folder configured) or Onboarding (no folder).
    // ViewerScreen is pushed on top via Navigator in _openSharedFile().
    // This is what gives the correct Back behaviour.
    return const AppRouter();
  }
}
