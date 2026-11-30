import 'sync_transport_stub.dart'
    if (dart.library.js_interop) 'sync_transport_web.dart'
    if (dart.library.io) 'sync_transport_io.dart' as impl;

String normalizeSyncUrl(String raw) => impl.normalizeSyncUrl(raw);
String defaultSyncUrl() => impl.defaultSyncUrl();
void resetSyncBackoff() => impl.resetSyncBackoff();
Future<String?> syncGet(String url) => impl.syncGet(url);
Future<bool> syncPost(String url, String body) => impl.syncPost(url, body);
void broadcastSync() => impl.broadcastSync();
void Function()? subscribeSync(void Function() onUpdate) => impl.subscribeSync(onUpdate);
