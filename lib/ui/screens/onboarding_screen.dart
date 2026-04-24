import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../providers/file_provider.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.folder_open, size: 80, color: Colors.pink),
              const SizedBox(height: 24),
              Text(
                'Welcome to Latha Designs',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.pink.shade800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'To get started, please select the folder where you keep your embroidery designs.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 48),
              ElevatedButton.icon(
                onPressed: () async {
                  var status = await Permission.manageExternalStorage.status;
                  if (!status.isGranted) {
                    await Permission.manageExternalStorage.request();
                  }

                  // Fallback for older Android or just try picking
                  String? selectedDirectory = await FilePicker.platform
                      .getDirectoryPath(dialogTitle: 'Select Designs Folder');

                  if (selectedDirectory != null) {
                    await ref
                        .read(rootFolderProvider.notifier)
                        .setPath(selectedDirectory);
                    // Navigation to Gallery is handled by main.dart watching rootFolderProvider
                  }
                },
                icon: const Icon(Icons.create_new_folder),
                label: const Text('Select Design Folder'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
