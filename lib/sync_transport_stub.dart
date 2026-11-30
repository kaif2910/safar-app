String normalizeSyncUrl(String raw) {
  var u = raw.trim();
  if (u.isEmpty) return 'http://127.0.0.1:8787/db';
  if (!u.startsWith('http://') && !u.startsWith('https://')) {
    u = 'http://$u';
  }
  final parsed = Uri.tryParse(u);
  if (parsed == null || parsed.host.isEmpty) return 'http://127.0.0.1:8787/db';
  final port = parsed.hasPort ? parsed.port : 8787;
  final path = (parsed.path.isEmpty || parsed.path == '/') ? '/db' : parsed.path;
  return Uri(scheme: parsed.scheme, host: parsed.host, port: port, path: path).toString();
}

String defaultSyncUrl() {
  const envUrl = String.fromEnvironment('SAFAR_API_URL');
  if (envUrl.trim().isNotEmpty) return normalizeSyncUrl(envUrl);
  return 'http://127.0.0.1:8787/db';
}

void resetSyncBackoff() {}
Future<String?> syncGet(String url) async => null;
Future<bool> syncPost(String url, String body) async => false;
void broadcastSync() {}
void Function()? subscribeSync(void Function() onUpdate) => null;
