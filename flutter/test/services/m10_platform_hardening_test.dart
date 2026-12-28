import 'dart:io';

import 'package:exam_trainer/app/startup_error_app.dart';
import 'package:exam_trainer/controllers/task_controller.dart';
import 'package:exam_trainer/core/config.dart';
import 'package:exam_trainer/core/result.dart';
import 'package:exam_trainer/services/import_service.dart';
import 'package:exam_trainer/services/library_service.dart';
import 'package:exam_trainer/services/platform_service.dart';
import 'package:exam_trainer/services/window_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../m3_test_utils.dart';

Map<String, Object?> _display({
  double width = 1920,
  double height = 1080,
  double visibleWidth = 1024,
  double visibleHeight = 600,
}) => {
  'id': '1',
  'name': 'Test Display',
  'size': {'width': width, 'height': height},
  'visiblePosition': {'dx': 0.0, 'dy': 0.0},
  'visibleSize': {'width': visibleWidth, 'height': visibleHeight},
  'scaleFactor': 1.0,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WindowManagerService', () {
    const windowChannel = MethodChannel('window_manager');
    const screenChannel = MethodChannel(
      'dev.leanflutter.plugins/screen_retriever',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<MethodCall> windowCalls;
    late Map<String, Object?> display;
    late bool fullscreen;

    setUp(() {
      windowCalls = [];
      display = _display();
      fullscreen = false;
      messenger.setMockMethodCallHandler(screenChannel, (call) async {
        switch (call.method) {
          case 'getPrimaryDisplay':
            return display;
          case 'getAllDisplays':
            return {
              'displays': [display],
            };
          case 'getCursorScreenPoint':
            return {'dx': 10.0, 'dy': 10.0};
        }
        return null;
      });
      messenger.setMockMethodCallHandler(windowChannel, (call) async {
        windowCalls.add(call);
        switch (call.method) {
          case 'isFullScreen':
            return fullscreen;
          case 'isMaximized':
          case 'isMinimized':
            return false;
          case 'getBounds':
            return {'x': 0.0, 'y': 0.0, 'width': 1180.0, 'height': 800.0};
        }
        return null;
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(windowChannel, null);
      messenger.setMockMethodCallHandler(screenChannel, null);
    });

    Object? argFor(String method, String key) {
      final call = windowCalls.lastWhere((c) => c.method == method);
      return (call.arguments as Map)[key];
    }

    test('initializes a centered window clamped to the work area', () async {
      const service = WindowManagerService();
      await service.initialize();
      // Let the unawaited show/focus callback run.
      await Future<void>.delayed(Duration.zero);

      expect(windowCalls.any((c) => c.method == 'ensureInitialized'), isTrue);
      expect(windowCalls.any((c) => c.method == 'setTitle'), isTrue);
      expect(argFor('setMinimumSize', 'width'), 600.0);
      expect(argFor('setMinimumSize', 'height'), 480.0);
      // 1180x800 initial request is clamped to the 1024x600 visible area.
      final bounds = windowCalls.where((c) => c.method == 'setBounds').toList();
      expect(bounds, isNotEmpty);
      expect((bounds.first.arguments as Map)['width'], 1024.0);
      expect((bounds.first.arguments as Map)['height'], 600.0);
      expect(windowCalls.any((c) => c.method == 'show'), isTrue);
      expect(windowCalls.any((c) => c.method == 'focus'), isTrue);
    });

    test('minimum size is clamped when the display is smaller', () async {
      display = _display(
        width: 500,
        height: 400,
        visibleWidth: 500,
        visibleHeight: 400,
      );
      await const WindowManagerService().initialize();
      expect(argFor('setMinimumSize', 'width'), 500.0);
      expect(argFor('setMinimumSize', 'height'), 400.0);
      final bounds = windowCalls.firstWhere(
        (c) => c.method == 'setBounds' && (c.arguments as Map)['width'] != null,
      );
      expect((bounds.arguments as Map)['width'], 500.0);
      expect((bounds.arguments as Map)['height'], 400.0);
    });

    test('fullscreen calls reach the native window manager', () async {
      const service = WindowManagerService();
      expect(await service.isFullscreen(), isFalse);
      await service.setFullscreen(true);
      final call = windowCalls.lastWhere((c) => c.method == 'setFullScreen');
      expect(call.arguments, {'isFullScreen': true});
      fullscreen = true;
      expect(await service.isFullscreen(), isTrue);
    });

    test('NoopWindowService never reports fullscreen', () async {
      const service = NoopWindowService();
      await service.setFullscreen(true);
      expect(await service.isFullscreen(), isFalse);
    });
  });

  group('mobile PDF import copy model', () {
    late M3Env env;
    setUp(() => env = M3Env.create('m10_mobile_'));
    tearDown(() => env.dispose());

    test(
      'copies picked PDFs into app storage by SHA-256 and keeps the name',
      () async {
        final db = await env.openFresh();
        addTearDown(db.close);
        final tasks = TaskController();
        addTearDown(tasks.dispose);
        final pdfsDir = p.join(env.tempDir.path, 'data', 'pdfs');
        final library = LibraryService(
          db,
          env.cacheDir,
          importCopyDir: pdfsDir,
        );
        final importer = PdfImportService(
          db: db,
          library: library,
          tasks: tasks,
        );
        final userDir = Directory(p.join(env.tempDir.path, 'user'))
          ..createSync(recursive: true);
        final picked = File(p.join(userDir.path, 'My exam.pdf'));
        File(p.join('test', 'fixtures', 'pdf', 'sample_40.pdf'))
            .copySync(picked.path);

        final outcome = await importer.importPaths([picked.path]);
        expect(outcome.errors, isEmpty);
        expect(outcome.lines, ['"My exam" added - 40 questions found.']);
        final rows = await db.pdfDao.listPdfs();
        expect(rows, hasLength(1));
        final row = rows.single;
        expect(row.name, 'My exam');
        expect(p.isWithin(pdfsDir, row.path), isTrue);
        expect(p.basename(row.path), '${sampleSha()}.pdf');
        expect(File(row.path).existsSync(), isTrue);
        expect(row.sha256, sampleSha());
        expect(library.status(row), 'ok');

        // Deleting the original picked file does not break the library entry.
        picked.deleteSync();
        expect(File(row.path).existsSync(), isTrue);
        expect(library.status(row), 'ok');

        // Importing the same content from another path reuses the stored copy.
        final second = File(p.join(userDir.path, 'Copy.pdf'));
        File(p.join('test', 'fixtures', 'pdf', 'sample_40.pdf'))
            .copySync(second.path);
        final duplicate = await importer.importPaths([second.path]);
        expect(duplicate.lines, ['"My exam" is already in the library.']);
        final stored = Directory(pdfsDir)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pdf'))
            .toList();
        expect(stored, hasLength(1));
      },
    );

    test('missing source reports the normal friendly PdfLoadError', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final library = LibraryService(
        db,
        env.cacheDir,
        importCopyDir: p.join(env.tempDir.path, 'data', 'pdfs'),
      );
      expect(
        () => library.prepare(p.join(env.tempDir.path, 'missing.pdf')),
        throwsA(
          isA<PdfLoadError>().having(
            (e) => e.message,
            'message',
            startsWith('The file was not found.'),
          ),
        ),
      );
    });

    test('relink stores the app-owned copy path', () async {
      final db = await env.openFresh();
      addTearDown(db.close);
      final pdfsDir = p.join(env.tempDir.path, 'data', 'pdfs');
      final library = LibraryService(db, env.cacheDir, importCopyDir: pdfsDir);
      final userDir = Directory(p.join(env.tempDir.path, 'user'))
        ..createSync(recursive: true);
      final picked = File(p.join(userDir.path, 'moved.pdf'));
      File(p.join('test', 'fixtures', 'pdf', 'sample_40.pdf'))
          .copySync(picked.path);
      final data = library.prepare(picked.path);
      final id = await db.pdfDao.addPdf(
        path: p.join(userDir.path, 'old.pdf'),
        name: 'Moved',
        sha256: data.sha,
        size: data.size,
        mtime: data.mtime,
        qCount: 40,
      );
      await library.relink(id, picked.path, data);
      final row = (await db.pdfDao.getPdf(id))!;
      expect(p.isWithin(pdfsDir, row.path), isTrue);
      expect(File(row.path).existsSync(), isTrue);
    });
  });

  group('startup and platform helpers', () {
    testWidgets(
      'StartupErrorApp reports the error without pretending to be empty',
      (tester) async {
        await tester.pumpWidget(
          const StartupErrorApp(
            message: 'The database file could not be opened',
          ),
        );
        expect(
          find.byKey(const ValueKey('startup-error-title')),
          findsOneWidget,
        );
        expect(find.text('The data could not be opened.'), findsOneWidget);
        expect(
          find.text('The database file could not be opened'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'mobile openDataFolder is unsupported and throws a clear message',
      () async {
        final android = PlatformService(platform: 'android');
        final ios = PlatformService(platform: 'ios');
        await expectLater(
          android.openFolder('/data'),
          throwsA(
            isA<UnsupportedError>().having(
              (e) => e.message,
              'message',
              contains('Opening the data folder is not available'),
            ),
          ),
        );
        await expectLater(
          ios.openFolder('/data'),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test('portable.flag next to the executable selects sibling data dir', () {
      final dir = Directory.systemTemp.createTempSync('m10_portable_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File(p.join(dir.path, 'portable.flag')).writeAsStringSync('');
      final paths = AppPaths.forCurrentPlatform(
        appDir: dir.path,
        environment: {'HOME': dir.path},
      );
      expect(paths.base, p.join(p.normalize(dir.path), 'data'));
      expect(paths.pdfsDir, p.join(paths.base, 'pdfs'));
    });
  });
}
