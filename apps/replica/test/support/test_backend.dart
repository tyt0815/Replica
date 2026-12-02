import 'package:replica/core/backend_request.dart';
import 'package:replica/core/replica_music_core.dart';

class TestBackend extends ReplicaMusicCoreBridge {
  TestBackend(this.respond);

  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) respond;
  final requests = <Map<String, dynamic>>[];
  final tokens = <BackendRequestToken>[];

  @override
  String get coreVersion => 'test';
  @override
  bool get isNativeLoaded => true;
  @override
  bool isReplicaPlaylist(String title) => title.endsWith('.rm');
  @override
  String? toRemotePlaylistTitle(String title) => '$title.rm';
  @override
  String toDisplayPlaylistTitle(String title) =>
      title.replaceFirst(RegExp(r'\.rm$'), '');
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) {
    requests.add(Map.of(request));
    return respond(request);
  }

  @override
  Future<Map<String, dynamic>> invokeRequest(
    Map<String, dynamic> request,
    BackendRequestToken token,
  ) {
    tokens.add(token);
    return super.invokeRequest(request, token);
  }
}
