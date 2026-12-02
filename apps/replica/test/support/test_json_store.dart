import 'dart:convert';
import 'dart:io';

import 'package:replica/core/json_storage.dart';

class TestJsonStore extends JsonFileStore {
  TestJsonStore({this.persistWrites = false});

  final bool persistWrites;
  final Map<String, String> _files = {};
  final Set<String> _deleted = {};

  @override
  Future<Object?> read(File file) async {
    if (_deleted.contains(file.path)) throw const FileSystemException();
    return jsonDecode(_files[file.path] ?? file.readAsStringSync());
  }

  @override
  Future<void> write(File file, Object data) async {
    _deleted.remove(file.path);
    _files[file.path] = jsonEncode(data);
    if (persistWrites) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(_files[file.path]!);
    }
  }

  @override
  Future<void> delete(File file) async {
    _files.remove(file.path);
    _deleted.add(file.path);
  }
}
