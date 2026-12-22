import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:jupiter/storage.dart';
import 'package:path_provider/path_provider.dart' as path;

typedef Callback = void Function(bool);
typedef IcsCallback = Future<void> Function(Stream<List<int>>);

class LocalFileActions {
  static Future<String> _getTempDirectory() async {
    return (await path.getTemporaryDirectory()).path;
  }

  static Future<String> _getDocumentsDirectory() async {
    return (await path.getApplicationDocumentsDirectory()).path;
  }

  static Future<String?> _getDownloadsFolder() async {
    return (await path.getDownloadsDirectory())?.path;
  }

  static Future<String?> openFilePicker(String dialogTitle) async {
    final result = await FilePicker.pickFile(
      dialogTitle: dialogTitle,
      initialDirectory: await _getDownloadsFolder(),
      type: FileType.custom,
      allowedExtensions: ['ics', 'ICS'],
    );
    return result?.path;
  }

  static Future<String> cloneFileToTemp(String sourcePath, String filename) async {
    final file = File(sourcePath);
    final fileBytes = await file.readAsBytes();
    final clone = File('${await _getDocumentsDirectory()}/$filename');
    if (await clone.exists()) {
      await clone.delete(recursive: false);
    }
    await clone.create(recursive: true);
    await clone.writeAsBytes(fileBytes, flush: true);
    return clone.path;
  }

  static Future<String> saveBytesToPersistentFile(List<int> bytes, String filename) async {
    final target = File('${await _getDocumentsDirectory()}/$filename');
    if (await target.exists()) {
      await target.delete(recursive: false);
    }
    await target.create(recursive: true);
    await target.writeAsBytes(bytes, flush: true);
    return target.path;
  }

  /// Deletes cached PDFs, installers and the calendar copy (logout).
  static Future<void> clearTempFiles() async {
    for (final dirPath in [await _getTempDirectory(), await _getDocumentsDirectory()]) {
      try {
        final dir = Directory(dirPath);
        if (!await dir.exists()) continue;
        await for (final entity in dir.list()) {
          if (entity is! File) continue;
          final lower = entity.path.toLowerCase();
          if (lower.endsWith('.pdf') ||
              lower.endsWith('.apk') ||
              lower.endsWith(IcsImportHelper.ICSFILENAME.toLowerCase())) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      } catch (_) {}
    }
  }

  static Future<Stream<List<int>>?> openFileReadStream(String filePath) async {
    if (filePath.isEmpty) return null;
    final file = File(filePath);
    if (!await file.exists()) {
      return null;
    }
    return file.openRead();
  }
}

class IcsImportHelper {
  static const String ICSFILENAME = 'OfflineUserCalendar.ics';

  static void onCalendarUploadAction(Callback onResult) {
    try {
      Future.delayed(Duration.zero, () async {
        final pickedPath = await LocalFileActions.openFilePicker('');
        if (pickedPath == null || pickedPath.isEmpty) {
          onResult(false);
          return;
        }
        final clonePath = await LocalFileActions.cloneFileToTemp(pickedPath, IcsImportHelper.ICSFILENAME);
        await DataCache.setICSFileLocation(clonePath);
        await DataCache.setHasICSFile(true);
        onResult(true);
      });
    } catch (_) {
      onResult(false);
    }
  }

  static Future<bool> importFromUrl(String rawUrl) async {
    try {
      var trimmed = rawUrl.trim();
      if (trimmed.startsWith('webcal://')) {
        trimmed = 'https://${trimmed.substring(9)}';
      }
      final uri = Uri.tryParse(trimmed);
      if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
        return false;
      }

      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 12);
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        client.close();
        return false;
      }

      final bytes = await res.fold<List<int>>(<int>[], (acc, chunk) {
        acc.addAll(chunk);
        return acc;
      });
      client.close();

      if (bytes.isEmpty) return false;
      final preview = utf8.decode(bytes.take(2048).toList(), allowMalformed: true);
      if (!preview.contains('BEGIN:VCALENDAR')) {
        return false;
      }

      final savedPath = await LocalFileActions.saveBytesToPersistentFile(bytes, ICSFILENAME);
      await DataCache.setICSFileLocation(savedPath);
      await DataCache.setHasICSFile(true);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> streamIcsFileContent(IcsCallback fileStream) async {
    final result = await LocalFileActions.openFileReadStream(DataCache.getICSFileLocation() ?? '');
    if (result == null) {
      return false;
    }
    await fileStream(result);
    return true;
  }
}
