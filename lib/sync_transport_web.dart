import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

DateTime? _backoffUntil;
web.BroadcastChannel? _channel;

bool _inBackoff() => _backoffUntil != null && DateTime.now().isBefore(_backoffUntil!);
void _markFailed() => _backoffUntil = DateTime.now().add(const Duration(seconds: 2));
void resetSyncBackoff() => _backoffUntil = null;

String normalizeSyncUrl(String raw) {
  var u = raw.trim();
  if (u.isEmpty) return defaultSyncUrl();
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
  try {
    final host = web.window.location.hostname;
    if (host.isNotEmpty) {
      return 'http://$host:8787/db';
    }
  } catch (_) {}
  return 'http://127.0.0.1:8787/db';
}

web.BroadcastChannel _getChannel() => _channel ??= web.BroadcastChannel('safar_sync_v2');

Future<String?> syncGet(String url) async {
  if (_inBackoff()) return null;
  try {
    final res = await web.window.fetch(url.toJS).toDart.timeout(const Duration(milliseconds: 10000));
    _backoffUntil = null;
    if (res.status == 200) {
      return (await res.text().toDart).toDart;
    }
    return null;
  } catch (_) {
    _markFailed();
    return null;
  }
}

Future<bool> syncPost(String url, String body) async {
  if (_inBackoff()) return false;
  try {
    final headers = web.Headers()..append('Content-Type', 'application/json');
    final init = web.RequestInit(method: 'POST', headers: headers, body: body.toJS);
    final res = await web.window.fetch(url.toJS, init).toDart.timeout(const Duration(milliseconds: 15000));
    _backoffUntil = null;
    return res.status >= 200 && res.status < 300;
  } catch (_) {
    _markFailed();
    return false;
  }
}

void broadcastSync() {
  try {
    _getChannel().postMessage('updated'.toJS);
  } catch (_) {}
}

void Function()? subscribeSync(void Function() onUpdate) {
  try {
    final ch = _getChannel();
    void handler(web.Event _) => onUpdate();
    final jsHandler = handler.toJS;
    ch.addEventListener('message', jsHandler);
    return () {
      try {
        ch.removeEventListener('message', jsHandler);
      } catch (_) {}
    };
  } catch (_) {
    return null;
  }
}
