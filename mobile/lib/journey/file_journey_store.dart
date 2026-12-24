import 'dart:convert';
import 'dart:io';

import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';

/// The journey under way, kept in one small file.
class FileJourneyStore implements JourneyStore {
  FileJourneyStore(this._file);

  final File _file;
  Future<void> _operation = Future<void>.value();

  @override
  Future<SavedJourney?> load() async {
    await _operation;
    if (!await _file.exists()) return null;

    try {
      final decoded = jsonDecode(await _file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return SavedJourney.fromJson(decoded);
      }
    } on Object {
      // A journey that cannot be read is not offered again; the app still opens.
    }
    return null;
  }

  @override
  Future<void> save(SavedJourney journey) {
    return _serialize(() async {
      await _file.parent.create(recursive: true);
      final temporary = File('${_file.path}.tmp');
      await temporary.writeAsString(jsonEncode(journey.toJson()), flush: true);
      try {
        await temporary.rename(_file.path);
      } on FileSystemException {
        if (await _file.exists()) await _file.delete();
        await temporary.rename(_file.path);
      }
    });
  }

  @override
  Future<void> clear() {
    return _serialize(() async {
      if (await _file.exists()) await _file.delete();
    });
  }

  Future<void> _serialize(Future<void> Function() work) {
    final result = _operation.then((_) => work());
    _operation = result.catchError((Object _) {});
    return result;
  }
}
