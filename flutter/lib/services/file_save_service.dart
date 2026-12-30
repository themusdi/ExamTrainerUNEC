/// Save-file dialog abstraction for exports (`filedialog.asksaveasfilename` in Python).
///
/// Screens use [FileSavePicker]; [FileSaveService] is the platform implementation backed by
/// `file_selector`. Widget tests inject a fake picker.
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

abstract interface class FileSavePicker {
  /// Returns the chosen destination path, or null when the dialog was cancelled.
  Future<String?> pickSavePath({
    required String title,
    required String suggestedName,
    required String typeLabel,
    required List<String> extensions,
    String? defaultExtension,
  });
}

/// Default save dialog using `file_selector`.
///
/// On platforms where the platform save dialog is not implemented (or the plugin is not
/// registered), the file is saved in the application documents folder under [suggestedName]
/// instead of failing, so PDF export still works on phones.
class FileSaveService implements FileSavePicker {
  const FileSaveService({this.documentsDirectory});

  /// Optional override for the fallback folder (tests).
  final Future<Directory> Function()? documentsDirectory;

  /// Returns a single safe filename component for use in save paths.
  static String sanitizeSuggestedName(String suggestedName) {
    var name = suggestedName.replaceAll('\\', '/').split('/').last;
    name = name
        .replaceAll(RegExp(r'[\x00-\x1F\x7F<>:"|?*]'), '_')
        .trim()
        .replaceAll(RegExp(r'^\.+'), '')
        .replaceAll(RegExp(r'[. ]+$'), '');
    if (name.isEmpty) return 'export';
    final stem = name.split('.').first.toUpperCase();
    if (RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$').hasMatch(stem)) {
      name = '_$name';
    }
    return name;
  }

  @override
  Future<String?> pickSavePath({
    required String title,
    required String suggestedName,
    required String typeLabel,
    required List<String> extensions,
    String? defaultExtension,
  }) async {
    final safeName = sanitizeSuggestedName(suggestedName);
    try {
      final location = await getSaveLocation(
        suggestedName: safeName,
        acceptedTypeGroups: [
          XTypeGroup(label: typeLabel, extensions: extensions),
        ],
      );
      if (location == null) return null;
      final path = location.path;
      if (path.isEmpty) return null;
      if (defaultExtension != null &&
          defaultExtension.isNotEmpty &&
          !path.toLowerCase().endsWith('.${defaultExtension.toLowerCase()}')) {
        return '$path.$defaultExtension';
      }
      return path;
    } on MissingPluginException {
      return _fallbackPath(safeName);
    } on UnimplementedError {
      return _fallbackPath(safeName);
    } on PlatformException {
      return _fallbackPath(safeName);
    }
  }

  Future<String> _fallbackPath(String suggestedName) async {
    if (documentsDirectory == null && Platform.isAndroid) {
      // Keep mobile exports reachable through USB/file managers when the
      // platform save dialog is unavailable.
      try {
        final external = await getExternalStorageDirectory();
        if (external != null) return p.join(external.path, suggestedName);
      } catch (_) {
        // Fall through to the app documents directory.
      }
    }
    final getter = documentsDirectory ?? getApplicationDocumentsDirectory;
    final dir = await getter();
    return p.join(dir.path, suggestedName);
  }
}
