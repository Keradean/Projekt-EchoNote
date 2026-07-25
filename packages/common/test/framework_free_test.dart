import 'dart:io';

import 'package:echonote_common/echonote_common.dart';
import 'package:test/test.dart';

void main() {
  test('common bleibt framework-frei (kein Flutter-Import)', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('package:flutter/') || src.contains('package:flutter_')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty, reason: 'Flutter-Imports gefunden: $offenders');
  });

  test('Result.fold liefert Ok/Err korrekt', () {
    const Result<int> ok = Ok(42);
    const Result<int> err = Err(AppError(code: 'X', userMessage: 'y'));
    expect(ok.fold((v) => v, (_) => -1), 42);
    expect(err.fold((v) => v, (e) => -1), -1);
    expect(ok.isOk, isTrue);
    expect(err.isErr, isTrue);
  });
}
