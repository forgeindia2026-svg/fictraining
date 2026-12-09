import 'dart:convert';
import 'package:web/web.dart' as web;

const String _kStorageKey = 'fic_candidate_session_v1';

Future<Map<String, dynamic>?> readPersistedSession() async {
  try {
    final raw = web.window.localStorage.getItem(_kStorageKey);
    if (raw == null || raw.trim().isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

Future<void> writePersistedSession(Map<String, dynamic> data) async {
  try {
    web.window.localStorage.setItem(_kStorageKey, jsonEncode(data));
  } catch (_) {}
}

Future<void> clearPersistedSession() async {
  try {
    web.window.localStorage.removeItem(_kStorageKey);
  } catch (_) {}
}
