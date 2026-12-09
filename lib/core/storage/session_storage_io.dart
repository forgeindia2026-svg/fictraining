import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

const String _kSessionFileName = 'fic_candidate_session_v1.json';

bool _isFlutterTest() {
  try {
    return Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

Future<File?> _sessionFile() async {
  if (_isFlutterTest()) return null;
  final dir = await getApplicationSupportDirectory();
  return File('${dir.path}${Platform.pathSeparator}$_kSessionFileName');
}

Future<Map<String, dynamic>?> readPersistedSession() async {
  try {
    final file = await _sessionFile();
    if (file == null || !await file.exists()) return null;
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

Future<void> writePersistedSession(Map<String, dynamic> data) async {
  try {
    final file = await _sessionFile();
    if (file == null) return;
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(data), flush: true);
  } catch (_) {}
}

Future<void> clearPersistedSession() async {
  try {
    final file = await _sessionFile();
    if (file != null && await file.exists()) {
      await file.delete();
    }
  } catch (_) {}
}
