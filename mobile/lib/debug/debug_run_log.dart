import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

void debugRunEvent(String event, [Map<String, Object?> fields = const {}]) {
  if (!kDebugMode || Platform.environment['FLUTTER_TEST'] == 'true') return;

  debugPrint(
    'PP_RUN ${jsonEncode({'at': DateTime.now().toUtc().toIso8601String(), 'event': event, ...fields}, toEncodable: (value) => '$value')}',
  );
}
