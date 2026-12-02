class BackendRequestCancelled implements Exception {
  const BackendRequestCancelled();
}

class BackendRequestToken {
  static int _sequence = 0;
  final String id = '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
  bool _cancelled = false;
  void Function()? _onCancel;

  bool get isCancelled => _cancelled;

  set onCancel(void Function()? callback) {
    _onCancel = callback;
    if (_cancelled) callback?.call();
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _onCancel?.call();
  }

  void check() {
    if (_cancelled) throw const BackendRequestCancelled();
  }
}
