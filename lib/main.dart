import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_handler/share_handler.dart';
import 'ui/screens/splash_screen.dart';
import 'providers/design_provider.dart';
import 'providers/file_provider.dart';
import 'dart:io';
import 'ui/screens/viewer_screen.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/gallery_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Check for shared file startup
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
    // Check if we have a shared file to open
    bool hasSharedFile = initialSharedPayload?.attachments?.isNotEmpty == true;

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
        nextScreen: _buildHome(ref, initialSharedPayload, hasSharedFile),
      ),
    );
  }

  Widget _buildHome(
    WidgetRef ref,
    SharedMedia? initialSharedPayload,
    bool hasSharedFile,
  ) {
    final rootPath = ref.watch(rootFolderProvider);

    if (hasSharedFile) {
      final path = initialSharedPayload!.attachments!.first?.path;
      if (path != null && File(path).existsSync()) {
        return StartupHandler(path: path);
      }
    }

    return rootPath == null || rootPath.isEmpty
        ? const OnboardingScreen()
        : const GalleryScreen();
  }
}

class StartupHandler extends ConsumerStatefulWidget {
  final String path;
  const StartupHandler({super.key, required this.path});

  @override
  ConsumerState<StartupHandler> createState() => _StartupHandlerState();
}

class _StartupHandlerState extends ConsumerState<StartupHandler> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(selectedFileProvider.notifier).state = File(widget.path);
    });
  }

  @override
  Widget build(BuildContext context) {
    return const ViewerScreen();
  }
}
