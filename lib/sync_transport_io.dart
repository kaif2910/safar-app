import 'dart:convert';
import 'dart:io';

DateTime? _backoffUntil;

bool _inBackoff() => _backoffUntil != null && DateTime.now().isBefore(_backoffUntil!);
void _markFailed() => _backoffUntil = DateTime.now().add(const Duration(seconds: 2));
void resetSyncBackoff() => _backoffUntil = null;

String normalizeSyncUrl(String raw) {
  var u = raw.trim();
  if (u.isEmpty) return 'http://127.0.0.1:8787/db';
  if (!u.startsWith('http://') && !u.startsWith('https://')) {
    u = 'http://$u';
  }
  final parsed = Uri.tryParse(u);
  if (parsed == null || parsed.host.isEmpty) return 'http://127.0.0.1:8787/db';
  final path = (parsed.path.isEmpty || parsed.path == '/') ? '/db' : parsed.path;
  if (parsed.scheme == 'https' && !parsed.hasPort) {
    return Uri(scheme: parsed.scheme, host: parsed.host, path: path).toString();
  }
  final port = parsed.hasPort ? parsed.port : 8787;
  return Uri(scheme: parsed.scheme, host: parsed.host, port: port, path: path).toString();
}

String defaultSyncUrl() {
  const envUrl = String.fromEnvironment('SAFAR_API_URL');
  if (envUrl.trim().isNotEmpty) return normalizeSyncUrl(envUrl);
  return 'http://127.0.0.1:8787/db';
}

Future<String?> syncGet(String url) async {
  if (_inBackoff()) return null;
  final client = HttpClient()..connectionTimeout = const Duration(milliseconds: 2200);
  try {
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close().timeout(const Duration(milliseconds: 10000));
    _backoffUntil = null;
    if (res.statusCode == HttpStatus.ok) {
      return await utf8.decoder.bind(res).join();
    }
    await res.drain<void>();
    return null;
  } catch (_) {
    _markFailed();
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<bool> syncPost(String url, String body) async {
  if (_inBackoff()) return false;
  final client = HttpClient()..connectionTimeout = const Duration(milliseconds: 2500);
  try {
    final req = await client.postUrl(Uri.parse(url));
    req.headers.contentType = ContentType.json;
    req.write(body);
    final res = await req.close().timeout(const Duration(milliseconds: 15000));
    await res.drain<void>();
    _backoffUntil = null;
    return res.statusCode >= 200 && res.statusCode < 300;
  } catch (_) {
    _markFailed();
    return false;
  } finally {
    client.close(force: true);
  }
}

void broadcastSync() {}
void Function()? subscribeSync(void Function() onUpdate) => null;
