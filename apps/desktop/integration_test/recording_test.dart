/// M8-ABNAHME: aufnehmen per Knopfdruck — an der echten App.
///
/// Zwei Läufe, die verschiedene Dinge beweisen:
///  1. **Deterministisch** (getaktete Testquelle): Der Knopf treibt wirklich die
///     M2-Engine, Segmente entstehen als Datei UND als Datensatz, jede Aufnahme
///     in ihrem eigenen Ordner, und der Stopp schreibt die Dauer fort.
///  2. **Echtes Mikrofon** (ffmpeg/PulseAudio, echte Aufnahmegeräte): Der Pfad,
///     den der Nutzer geht. Hier zählt nicht der Inhalt, sondern dass die Kette
///     Gerät → ffmpeg → Scratch → Opus → Datenbank real trägt.
///
/// Aufruf: `flutter test integration_test/recording_test.dart -d linux`
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/recording_page.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_database/echonote_database.dart'
    show EchoNoteDatabase, DriftProjectRepository, DriftSegmentRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

final _project = Project(
  id: const ProjectId('p1'),
  name: 'Vorlesung',
  createdAt: DateTime(2026),
  storagePath: '',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_rec_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: _project.id,
      name: _project.name,
      createdAt: _project.createdAt,
      storagePath: tmp.path,
    ));
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Baut die Seite mit echter Datenbank; die PCM-Quelle ist einstellbar,
  /// damit ein Lauf deterministisch und einer am echten Mikrofon läuft.
  Future<ProviderContainer> pumpPage(
    WidgetTester tester, {
    required PcmSource Function() source,
    Duration segmentDuration = const Duration(seconds: 2),
    Key? key,
  }) async {
    final container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '',
        whisperModel: '',
        vadModel: '',
        llamaBinary: '',
        llmModel: '',
      )),
      databaseProvider.overrideWithValue(db),
      recordingControllerProvider.overrideWith((ref, id) {
        final c = AudioRecordingController(
          audioDir: ref.watch(configProvider).audioDirFor(id),
          source: source(),
          encoder: const FfmpegOpusEncoder(),
          segmentRepository: ref.watch(segmentRepositoryProvider),
          recordingId: id,
          // Kurze Segmente, damit der Test in Sekunden sieht, was im Betrieb
          // alle fünf Minuten passiert.
          segmentDuration: segmentDuration,
        );
        ref.onDispose(c.dispose);
        return c;
      }),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: RecordingPage(key: key, project: _project)),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  /// Pumpt in Echtzeit — die Engine schreibt in echten Sekunden.
  Future<void> pumpFor(WidgetTester tester, Duration d) async {
    final until = DateTime.now().add(d);
    while (DateTime.now().isBefore(until)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('REAL: Startknopf treibt die M2-Engine — Segmente entstehen als '
      'Datei und als Datensatz', (tester) async {
    await pumpPage(tester, source: () => FakePcmSource(chunkMs: 100));

    expect(find.byKey(const Key('recording-indicator')), findsNothing,
        reason: 'vor dem Start läuft kein Mikrofon — und das zeigt die App auch');

    await tester.tap(find.byKey(const Key('start-recording')));
    await tester.pump();
    await pumpFor(tester, const Duration(seconds: 5));

    // Der Aufnahmeindikator ist sichtbar, solange aufgenommen wird (Kap. 08).
    expect(find.byKey(const Key('recording-indicator')), findsOneWidget);
    expect(find.text('Mikrofon läuft'), findsOneWidget);

    await tester.tap(find.byKey(const Key('stop-recording')));
    await pumpFor(tester, const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('recording-done')), findsOneWidget);

    // --- Gegen die echte Datenbank prüfen, nicht gegen die Oberfläche ---
    final recordings = await db.customSelect(
      'SELECT id, duration_ms, status FROM recordings',
    ).get();
    expect(recordings, hasLength(1), reason: 'der Start legt die Aufnahme an');
    final recordingId = recordings.single.read<String>('id');
    expect(recordings.single.read<String>('status'), 'done');
    expect(recordings.single.read<int>('duration_ms'), greaterThan(0),
        reason: 'die Dauer kommt aus den geschriebenen Segmenten');

    final segments = (await DriftSegmentRepository(db)
            .byRecording(RecordingId(recordingId)))
        .valueOrNull!;
    expect(segments, isNotEmpty,
        reason: 'ohne recordingId in der DI wären Dateien entstanden, aber '
            'keine Datensätze — genau die Lücke, die M8 schließt');
    for (final s in segments) {
      expect(s.filePath, contains('/audio/$recordingId/'),
          reason: 'jede Aufnahme hat ihren eigenen Ordner');
      expect(File(s.filePath).existsSync(), isTrue);
      expect(File(s.filePath).lengthSync(), greaterThan(0));
      expect(s.transcriptionStatus, TranscriptionStatus.pending);
    }
    expect(find.textContaining('${segments.length} Segment'), findsOneWidget,
        reason: 'die Anzeige zählt, was gesichert ist — nicht, was läuft');
  });

  testWidgets('ZWEITE Aufnahme überschreibt die erste nicht', (tester) async {
    for (var run = 0; run < 2; run++) {
      // Eigener Key je Durchgang: Sonst hielte Flutter den State der ersten
      // Seite fest, und der Startknopf wäre gar nicht mehr da.
      await pumpPage(tester,
          source: () => FakePcmSource(chunkMs: 100), key: ValueKey('run$run'));
      await tester.tap(find.byKey(const Key('start-recording')));
      await tester.pump();
      await pumpFor(tester, const Duration(seconds: 3));
      await tester.tap(find.byKey(const Key('stop-recording')));
      await pumpFor(tester, const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    final rows = await db.customSelect('SELECT id FROM recordings').get();
    expect(rows, hasLength(2));

    // Je Aufnahme die Dateipfade sammeln — und zwar getrennt. Nur so fällt auf,
    // wenn beide dieselbe Datei meinen.
    final perRecording = <String, List<String>>{};
    for (final r in rows) {
      final id = r.read<String>('id');
      final segs =
          (await DriftSegmentRepository(db).byRecording(RecordingId(id)))
              .valueOrNull!;
      expect(segs, isNotEmpty);
      perRecording[id] = segs.map((s) => s.filePath).toList();
    }

    // Der Punkt: In einem gemeinsamen Ordner hieße das erste Segment beider
    // Aufnahmen `part_0001.opus` — die zweite hätte die erste überschrieben.
    // Die Datenbank sähe dabei unauffällig aus (zwei Aufnahmen, Segmente da),
    // und die Datei existierte auch — nur mit dem falschen Inhalt. Geprüft
    // wird deshalb die **Überschneidung**, nicht die bloße Existenz.
    final first = perRecording.values.first.toSet();
    final second = perRecording.values.last.toSet();
    expect(first.intersection(second), isEmpty,
        reason: 'zwei Aufnahmen dürfen sich keine Datei teilen — sonst hat die '
            'zweite die erste überschrieben');

    final allPaths = perRecording.values.expand((p) => p).toList();
    expect(allPaths.toSet().length, allPaths.length,
        reason: 'jedes Segment braucht seine eigene Datei');
    for (final p in allPaths) {
      expect(File(p).existsSync(), isTrue);
      expect(File(p).lengthSync(), greaterThan(0));
    }
  });

  testWidgets('ECHTES MIKROFON: die Kette Gerät → ffmpeg → Opus → Datenbank '
      'trägt', (tester) async {
    await pumpPage(
      tester,
      source: FfmpegPcmSource.new,
      segmentDuration: const Duration(seconds: 3),
    );

    await tester.tap(find.byKey(const Key('start-recording')));
    await tester.pump();
    // Echtes Aufnahmegerät, echte Zeit: 8 s ergeben mindestens zwei Segmente.
    await pumpFor(tester, const Duration(seconds: 8));

    expect(find.text('Mikrofon läuft'), findsOneWidget);

    await tester.tap(find.byKey(const Key('stop-recording')));
    await pumpFor(tester, const Duration(seconds: 4));
    await tester.pumpAndSettle();

    final recordingId = (await db.customSelect('SELECT id FROM recordings')
            .getSingle())
        .read<String>('id');
    final segments = (await DriftSegmentRepository(db)
            .byRecording(RecordingId(recordingId)))
        .valueOrNull!;

    expect(segments.length, greaterThanOrEqualTo(2),
        reason: 'bei 3-s-Segmenten müssen in 8 s mindestens zwei abgeschlossen '
            'worden sein');
    var totalBytes = 0;
    for (final s in segments) {
      final f = File(s.filePath);
      expect(f.existsSync(), isTrue);
      totalBytes += f.lengthSync();
    }
    expect(totalBytes, greaterThan(0));
    // ignore: avoid_print
    print('ECHTES MIKROFON: ${segments.length} Segmente, $totalBytes Bytes '
        'Opus in ${tmp.path}/audio/$recordingId');
  });
}
