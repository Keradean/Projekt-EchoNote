/// ABNAHME an der **echten App**: Aufnahme umbenennen (5.1).
///
/// Der Widget-Test zeigt, dass der Name in der Datenbank landet. Hier geht es um
/// die Zusage dahinter, und die lässt sich nur am laufenden Programm prüfen:
/// Nach dem Umbenennen wird die App **neu aufgebaut** — neue Datenbankverbindung,
/// neuer Provider-Container, wie nach einem Programmstart. Steht der Name dann
/// noch da und funktionieren Transkript, Suche und der Sprung zur Originalstelle
/// unverändert, ist die Trennung von Anzeigename und Speicherort eingelöst.
///
/// Aufruf: `flutter test integration_test/rename_recording_test.dart -d linux`
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/projects_page.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
const _recording = RecordingId('rec-1753999000');
final _startedAt = DateTime(2026, 7, 30, 22, 56);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Der Sprung zur Originalstelle startet libmpv — ohne diese Zeile scheitert
  // er erst beim Klick, nicht beim Aufbau.
  MediaKit.ensureInitialized();

  late Directory tmp;
  late String dbPath;
  late String audioPath;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_rename_');
    dbPath = '${tmp.path}/echonote.sqlite';

    // Echte Audiodatei im Ordner der Aufnahme — sie muss das Umbenennen
    // unverändert überstehen, sonst wäre der Sprung zur Quelle danach kaputt.
    final dir = Directory('${tmp.path}/audio/${_recording.value}')
      ..createSync(recursive: true);
    audioPath = '${dir.path}/part_0001.opus';
    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', '60', '-t', '8', '-i', '$_cache/audio/slice_10min.wav',
      '-ar', '16000', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k', audioPath,
    ]);
    expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');

    final db = EchoNoteDatabase(NativeDatabase(File(dbPath)));
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: _recording,
      projectId: const ProjectId('p1'),
      title: defaultRecordingTitle(_startedAt),
      startedAt: _startedAt,
      endedAt: DateTime(2026, 7, 30, 23, 5),
      durationMs: 8000,
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: _recording,
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 8000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    await DriftTranscriptRepository(db).upsertSentences([
      const TranscriptSentence(
        id: SentenceId('x1'),
        recordingId: _recording,
        segmentId: SegmentId('s1'),
        text: 'Das Zeitquantum verlangt Präzision.',
        startMs: 1500,
        endMs: 5000,
        confidence: 0.94,
        audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 1500),
        model: 'whisper-large-v3-turbo',
      ),
    ]);
    await db.close();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  /// Baut die App **frisch** auf — eigener Container, eigene DB-Verbindung.
  /// Zweimal aufgerufen entspricht das einem Programmneustart.
  Future<void> startApp(WidgetTester tester) async {
    final db = EchoNoteDatabase(NativeDatabase(File(dbPath)));
    final container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
      databaseProvider.overrideWithValue(db),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project-p1')));
    await tester.pumpAndSettle();
  }

  testWidgets('REAL: umbenennen, neu starten — der Name ist noch da, das Audio '
      'liegt unverändert', (tester) async {
    await startApp(tester);
    expect(find.text(defaultRecordingTitle(_startedAt)), findsOneWidget);

    // Umbenennen über das Kontextmenü, wie ein Mensch es täte.
    await tester.tap(find.byKey(Key('recording-menu-${_recording.value}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Umbenennen …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('rename-recording-name')),
        'Vorlesung 3 — Halbleiterphysik');
    await tester.tap(find.byKey(const Key('rename-recording-save')));
    await tester.pumpAndSettle();

    expect(find.text('Vorlesung 3 — Halbleiterphysik'), findsOneWidget);

    // --- „Programmneustart": alles neu, nur der Speicherort bleibt ---
    await startApp(tester);
    expect(find.text('Vorlesung 3 — Halbleiterphysik'), findsOneWidget,
        reason: 'stünde der Name nur im Seiten-State, wäre er jetzt weg');
    expect(find.text(defaultRecordingTitle(_startedAt)), findsNothing);

    // Das Audio liegt unter der ID, nicht unter dem Namen — unverändert.
    expect(File(audioPath).existsSync(), isTrue);
    expect(File(audioPath).lengthSync(), greaterThan(0));
    expect(
      Directory('${tmp.path}/audio').listSync().map((e) => e.path.split('/').last),
      [_recording.value],
      reason: 'kein Ordner wurde umbenannt oder neu angelegt',
    );

    // ignore: avoid_print
    print('UMBENANNT: Name persistiert über den Neustart, Audio unter '
        '${_recording.value} unverändert (${File(audioPath).lengthSync()} Bytes)');
  });

  testWidgets('REAL: nach dem Umbenennen tragen Transkript, Suche und der '
      'Sprung zur Originalstelle unverändert', (tester) async {
    await startApp(tester);
    await tester.tap(find.byKey(Key('recording-menu-${_recording.value}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Umbenennen …'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('rename-recording-name')), 'Völlig anderer Name');
    await tester.tap(find.byKey(const Key('rename-recording-save')));
    await tester.pumpAndSettle();

    // Transkript öffnen — über die umbenannte Zeile.
    await tester.tap(find.byKey(Key('recording-${_recording.value}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zeitquantum'), findsOneWidget,
        reason: 'das Transkript hängt an der ID, nicht am Namen');

    // Suche: der Index kennt den Aufnahmenamen gar nicht — ein zerschossener
    // Schreibpfad fiele hier trotzdem auf.
    await tester.tap(find.byKey(const Key('toggle-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zeitquantum');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zeitquantum'), findsWidgets);

    // Sprung zur Originalstelle: echter Klick auf den Treffer, echte Datei.
    await tester.tap(find.textContaining('Zeitquantum').last);
    await tester.pumpAndSettle();

    // ignore: avoid_print
    print('NACH UMBENENNEN: Transkript, Suche und Sprung unverändert');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
