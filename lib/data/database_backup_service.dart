import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

class DatabaseBackupService {
  static const MethodChannel _channel = MethodChannel(
    'com.eshokfix.mobile/database_backup',
  );

  Future<String?> exportDatabase({
    required String sourcePath,
    required String suggestedName,
  }) async {
    if (Platform.isIOS) {
      final file = File(sourcePath);
      if (!await file.exists()) throw const FileSystemException('No se encontró el respaldo.');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, name: suggestedName, mimeType: 'application/octet-stream')],
        subject: suggestedName,
      ));
      return file.path;
    }
    return _channel.invokeMethod<String>('exportDatabaseBackup', {
      'sourcePath': sourcePath,
      'fileName': suggestedName,
    });
  }

  Future<String?> pickDatabaseBackup() async {
    if (Platform.isIOS) {
      final picked = await FilePicker.platform.pickFiles(type: FileType.any, withData: false);
      final path = picked?.files.singleOrNull?.path;
      if (path == null) return null;
      final source = File(path);
      if (!await source.exists()) throw const FileSystemException('No se pudo abrir el respaldo seleccionado.');
      final destination = File('${Directory.systemTemp.path}/eshokfix-restore-${DateTime.now().microsecondsSinceEpoch}.db');
      await source.copy(destination.path);
      return destination.path;
    }
    return _channel.invokeMethod<String>('pickDatabaseBackup');
  }

  Future<String?> exportEvidence({
    required String sourcePath,
    required String suggestedName,
    required String mimeType,
  }) async {
    if (Platform.isIOS) {
      final file = File(sourcePath);
      if (!await file.exists()) throw const FileSystemException('No se encontró el archivo de evidencia.');
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, name: suggestedName, mimeType: mimeType)],
        subject: suggestedName,
      ));
      return file.path;
    }
    return _channel.invokeMethod<String>('exportEvidence', {
      'sourcePath': sourcePath,
      'fileName': suggestedName,
      'mimeType': mimeType,
    });
  }
}
