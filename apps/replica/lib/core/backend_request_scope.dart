import 'backend_request.dart';
import 'replica_music_core.dart';

class BackendRequestScope {
  BackendRequestScope(this.core);

  final ReplicaMusicCoreBridge core;
  final Map<Object, BackendRequestToken> _requests = {};

  Future<Map<String, dynamic>> run(
    Object key,
    Map<String, dynamic> request,
  ) async {
    final token = BackendRequestToken();
    _requests.remove(key)?.cancel();
    _requests[key] = token;
    try {
      return await core.invokeRequest(request, token);
    } finally {
      if (identical(_requests[key], token)) _requests.remove(key);
    }
  }

  void cancel(Object key) => _requests.remove(key)?.cancel();

  void cancelAll() {
    final tokens = _requests.values.toList();
    _requests.clear();
    for (final token in tokens) {
      token.cancel();
    }
  }
}
