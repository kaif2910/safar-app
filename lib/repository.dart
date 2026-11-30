import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'sync_transport.dart';

/// Persistence boundary: saves immediately to SharedPreferences, broadcasts
/// instant same-browser notifications, and syncs via the Python+MySQL HTTP server.
abstract class Repository {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> data);
}

class LocalRepository implements Repository {
  LocalRepository({String? syncUrl}) : _explicitUrl = syncUrl != null ? normalizeSyncUrl(syncUrl) : null;

  static const _k = 'safar_db_v2';
  static const _kUrl = 'safar_api_url_v1';

  final String? _explicitUrl;
  String? _savedCustomUrl;
  bool _loadedUrl = false;
  bool lastRemoteOk = false;

  String get syncUrl {
    if (_explicitUrl != null) return _explicitUrl;
    const envUrl = String.fromEnvironment('SAFAR_API_URL');
    if (envUrl.trim().isNotEmpty) return defaultSyncUrl();
    return _savedCustomUrl ?? defaultSyncUrl();
  }

  Future<void> _ensureUrlLoaded() async {
    if (_loadedUrl) return;
    _loadedUrl = true;
    if (_explicitUrl != null) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kUrl);
    if (saved != null && saved.trim().isNotEmpty) {
      _savedCustomUrl = normalizeSyncUrl(saved);
    }
  }

  Future<bool> setCustomSyncUrl(String? raw) async {
    final prefs = await SharedPreferences.getInstance();
    if (raw == null || raw.trim().isEmpty) {
      _savedCustomUrl = null;
      await prefs.remove(_kUrl);
    } else {
      final norm = normalizeSyncUrl(raw);
      _savedCustomUrl = norm;
      await prefs.setString(_kUrl, norm);
    }
    _loadedUrl = true;
    resetSyncBackoff();
    final probe = await syncGet(syncUrl);
    lastRemoteOk = probe != null && probe.isNotEmpty;
    return lastRemoteOk;
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    await _ensureUrlLoaded();
    final remote = await syncGet(syncUrl);
    if (remote != null && remote.isNotEmpty) {
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(remote));
        lastRemoteOk = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_k, remote);
        return decoded;
      } catch (_) {}
    }
    lastRemoteOk = false;

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final s = prefs.getString(_k);
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(Map<String, dynamic> d) async {
    await _ensureUrlLoaded();
    final encoded = jsonEncode(d);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_k, encoded);
    broadcastSync();
    final ok = await syncPost(syncUrl, encoded);
    lastRemoteOk = ok;
  }
}

class MemoryRepository implements Repository {
  Map<String, dynamic>? data;
  @override
  Future<Map<String, dynamic>?> read() async => data;
  @override
  Future<void> write(Map<String, dynamic> d) async => data = jsonDecode(jsonEncode(d));
}
