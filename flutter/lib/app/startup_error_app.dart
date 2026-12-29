import 'package:material_ui/material_ui.dart';

import '../core/config.dart';

/// Shown instead of the main app when the data folder or database cannot be
/// opened. Mirrors the Python startup error dialog: report the failure clearly
/// and do not pretend the library is empty. No file is modified or deleted.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      AppConfig.appName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'The data could not be opened.',
                      key: const ValueKey('startup-error-title'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your files were not changed. Check that the data folder '
                      'is writable and has free space, then start the program '
                      'again.',
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      message,
                      key: const ValueKey('startup-error-details'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
