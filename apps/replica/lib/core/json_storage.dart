import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

Future<Object?> decodeJson(String source) async => source.length >= 64 * 1024
    ? compute(jsonDecode, source)
    : jsonDecode(source);

Future<String> encodeJson(Object data) async {
  var remaining = 128;
  bool large(Object? value) {
    if (--remaining <= 0) return true;
    if (value is List) return value.any(large);
    if (value is Map) return value.values.any(large);
    return false;
  }

  return large(data) ? compute(jsonEncode, data) : jsonEncode(data);
}

class JsonFileStore {
  Future<void> _writes = Future<void>.value();

  Future<Object?> read(File file) async =>
      decodeJson(await file.readAsString());

  Future<void> write(File file, Object data) {
    final encoded = encodeJson(data);
    return _enqueue(() async {
      final payload = await encoded;
      await file.parent.create(recursive: true);
      final temporary = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      try {
        await temporary.writeAsString(payload);
        try {
          await temporary.rename(file.path);
        } on FileSystemException {
          if (await file.exists()) await file.delete();
          await temporary.rename(file.path);
        }
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
    });
  }

  Future<void> delete(File file) => _enqueue(() async {
    if (await file.exists()) await file.delete();
  });

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _writes.then((_) => action());
    _writes = result.catchError((Object _) {});
    return result;
  }
}
