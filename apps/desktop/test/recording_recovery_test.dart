/// M8: Wiederherstellung über **alle** Aufnahmeordner (Invariante 3).
///
/// Mit dem eigenen Ordner je Aufnahme genügt `recoverPending()` einer einzelnen
/// Steuerung nicht mehr: Nach einem Absturz startet der Nutzer die App neu und
/// legt vielleicht nie wieder eine Aufnahme mit derselben ID an — niemand
/// schaut dann je wieder in diesen Ordner. Geprüft wird deshalb der Weg beim
/// **Programmstart** und dass die geretteten Segmente bei **ihrer eigenen**
/// Aufnahme landen, nicht bei der nächsten.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late ProviderContainer container;

  /// Schreibt ein liegengebliebenes Scratch-PCM, wie es ein Absturz hinterlässt.
  void leaveScratch(String recordingId, {required int ms}) {
    final dir = Directory('${tmp.path}/audio/$recordingId/.scratch')
      ..createSync(recursive: true);
    final bytes = Uint8List(PcmFormat.bytesForMs(ms));
    for (var i = 0; i < bytes.length; i += 2) {
      bytes[i] = i & 0xFF;
    }
    File('${dir.path}/seg_0001.pcm').writeAsBytesSync(bytes);
  }

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m8_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));

    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    for (final id in const ['rec-abgestuerzt', 'rec-spaeter']) {
      await DriftRecordingRepository(db).upsert(Recording(
        id: RecordingId(id),
        projectId: const ProjectId('p1'),
        title: id,
        startedAt: DateTime(2026),
      ));
    }

    container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '',
        whisperModel: '',
        vadModel: '',
        llamaBinary: '',
        llmModel: '',
      )),
      databaseProvider.overrideWithValue(db),
    ]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  test('liegengebliebenes Scratch wird beim Start gefunden und der RICHTIGEN '
      'Aufnahme zugeordnet', () async {
    leaveScratch('rec-abgestuerzt', ms: 3000);

    final recovered =
        await container.read(recoverPendingRecordingsProvider.future);
    expect(recovered, 1, reason: 'das Scratch war nicht leer');

    final segments = (await DriftSegmentRepository(db)
            .byRecording(const RecordingId('rec-abgestuerzt')))
        .valueOrNull!;
    expect(segments, hasLength(1));
    expect(segments.single.filePath, contains('/rec-abgestuerzt/'),
        reason: 'die Datei gehört in den Ordner IHRER Aufnahme');
    expect(File(segments.single.filePath).existsSync(), isTrue,
        reason: 'aus dem rohen PCM muss eine spielbare Opus-Datei geworden sein');
    expect(segments.single.byteSize, greaterThan(0));
    expect(segments.single.transcriptionStatus, TranscriptionStatus.pending,
        reason: 'gerettetes Material gehört in die Transkriptionswarteschlange');

    // Der Kern der Trennung: Die spätere Aufnahme erbt nichts.
    final other = (await DriftSegmentRepository(db)
            .byRecording(const RecordingId('rec-spaeter')))
        .valueOrNull!;
    expect(other, isEmpty,
        reason: 'Segmente einer abgestürzten Sitzung dürfen nicht der nächsten '
            'Aufnahme zugeschlagen werden — die Zeitachse wäre erfunden');
  });

  test('mehrere abgestürzte Aufnahmen werden getrennt wiederhergestellt',
      () async {
    leaveScratch('rec-abgestuerzt', ms: 2000);
    leaveScratch('rec-spaeter', ms: 2000);

    expect(await container.read(recoverPendingRecordingsProvider.future), 2);
    for (final id in const ['rec-abgestuerzt', 'rec-spaeter']) {
      final segs =
          (await DriftSegmentRepository(db).byRecording(RecordingId(id)))
              .valueOrNull!;
      expect(segs, hasLength(1), reason: '$id muss genau sein Segment haben');
      expect(segs.single.filePath, contains('/$id/'));
    }
  });

  test('leeres Scratch erzeugt keine Geisteraufnahme', () async {
    Directory('${tmp.path}/audio/rec-abgestuerzt/.scratch')
        .createSync(recursive: true);
    File('${tmp.path}/audio/rec-abgestuerzt/.scratch/seg_0001.pcm')
        .writeAsBytesSync(Uint8List(0));

    expect(await container.read(recoverPendingRecordingsProvider.future), 0);
    expect(
      (await DriftSegmentRepository(db)
              .byRecording(const RecordingId('rec-abgestuerzt')))
          .valueOrNull,
      isEmpty,
    );
  });

  test('ohne Aufnahmeordner passiert nichts', () async {
    expect(await container.read(recoverPendingRecordingsProvider.future), 0);
  });
}
