import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

Future<Object?> decodeJson(String source) async => source.length >= 64 * 1024
    ? compute(jsonDecode, source)
    : jsonDecode(source);

Future<String> encodeJson(Object data) async {
  var remaining = 128;
  var characters = 64 * 1024;
  bool large(Object? value) {
    if (--remaining <= 0) return true;
    if (value is String) {
      characters -= value.length;
      if (characters <= 0) return true;
    }
    if (value is List) return value.any(large);
    if (value is Map) return value.values.any(large);
    return false;
  }

  return large(data) ? compute(jsonEncode, data) : jsonEncode(data);
}

class JsonFileStore {
  final Map<String, Future<void>> _writes = {};

  Future<Object?> read(File file) async =>
      decodeJson(await file.readAsString());

  Future<void> write(File file, Object data) {
    final encoded = encodeJson(data);
    encoded.ignore();
    return _enqueue(file, () async {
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

  Future<void> delete(File file) => _enqueue(file, () async {
    if (await file.exists()) await file.delete();
  });

  Future<void> _enqueue(File file, Future<void> Function() action) {
    final key = file.absolute.uri.normalizePath().toString();
    final previous = _writes[key] ?? Future<void>.value();
    final result = previous.then((_) => action());
    final settled = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _writes[key] = settled;
    settled.then((_) {
      if (identical(_writes[key], settled)) _writes.remove(key);
    });
    return result;
  }
}
