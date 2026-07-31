/// ABNAHME an der **echten App**: Der Transkriptionslauf überlebt die Bedienung.
///
/// Der Widget-Test beweist die Mechanik mit einem angehaltenen Whisper-Ersatz.
/// Hier läuft das echte whisper.cpp mit dem echten Modell auf echtem Audio —
/// weil genau in dieser Kette der Fehler steckte: Das Transkript entstand
/// vollständig und wurde nie angezeigt (`docs/BEFUND-transkript-anzeige.md`).
///
/// Geprüft wird die Bewegung, die dazu führte: starten, **während des Laufs**
/// die Seite verlassen, zurückkommen. Und die Verschärfung: Ein Lauf erfasst
/// alle offenen Segmente, also muss auch die **zweite** Aufnahme ohne Neustart
/// sichtbar werden.
///
/// Aufruf: `flutter test integration_test/transcription_run_test.dart -d linux`
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/diagnostics.dart';
import 'package:echonote/projects_page.dart';
import 'package:echonote/recording_page.dart';
import 'package:echonote/transcription_run.dart';
import 'package:echonote_audio_engine/echonote_audio_engine.dart';
import 'package:echonote_database/echonote_database.dart'
    show
        EchoNoteDatabase,
        DriftProjectRepository,
        DriftRecordingRepository,
        DriftSegmentRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;

  final project = Project(
    id: const ProjectId('p1'),
    name: 'Vorlesung',
    createdAt: DateTime(2026, 7),
    storagePath: '',
  );

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_lauf_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: project.id,
      name: project.name,
      createdAt: project.createdAt,
      storagePath: tmp.path,
    ));
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Zwei Aufnahmen mit je einem echten Segment, beide offen — ein einziger
  /// Lauf erfasst also beide. Das ist der Fall aus dem Befund.
  Future<void> seedTwoOpenRecordings() async {
    for (final (rec, title, from) in const [
      ('r1', 'Erste Aufnahme', '60'),
      ('r2', 'Zweite Aufnahme', '120'),
    ]) {
      final dir = Directory('${tmp.path}/audio/$rec')..createSync(recursive: true);
      final path = '${dir.path}/part_0001.opus';
      final ff = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', from, '-t', '8', '-i', '$_cache/audio/slice_10min.wav',
        '-ar', '16000', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k', path,
      ]);
      expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');

      await DriftRecordingRepository(db).upsert(Recording(
        id: RecordingId(rec),
        projectId: project.id,
        title: title,
        startedAt: DateTime(2026, 7, 30, 10),
      ));
      await DriftSegmentRepository(db).upsert(Segment(
        id: SegmentId('${rec}_s1'),
        recordingId: RecordingId(rec),
        index: 1,
        filePath: path,
        startMs: 0,
        endMs: 8000,
        finalized: true,
      ));
    }
  }

  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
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
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  /// Wartet auf echte Arbeit. `pumpAndSettle` scheidet aus: Der Indikator tickt
  /// im Sekundentakt, es kommt während des Laufs nie zur Ruhe.
  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() done, {
    Duration timeout = const Duration(minutes: 5),
    String what = '',
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (done()) return;
    }
    fail('Zeitüberschreitung beim Warten auf: $what');
  }

  /// Pumpt in Echtzeit — Mikrofon und Encoder schreiben in echten Sekunden.
  Future<void> realTime(WidgetTester tester, Duration d) async {
    final until = DateTime.now().add(d);
    while (DateTime.now().isBefore(until)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> openRecording(WidgetTester tester, String key) async {
    if (find.byKey(Key('recording-$key')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('project-p1')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(Key('recording-$key')));
    await tester.pumpAndSettle();
  }

  testWidgets('REAL: starten, weggehen, zurückkommen — beide Transkripte sind '
      'ohne Neustart da', (tester) async {
    await seedTwoOpenRecordings();
    final container = await pumpApp(tester);

    await openRecording(tester, 'r1');
    expect(find.text('Noch kein Transkript vorhanden.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('run-transcription')));
    await tester.pump();
    expect(find.byKey(const Key('transcription-running')), findsOneWidget);

    // Mitten im echten Whisper-Lauf zurück zur Übersicht. Erst wenn die
    // Transkriptseite wirklich weg ist, sagt die nächste Zeile etwas aus —
    // während der Animation liegen beide Leisten übereinander.
    await tester.pageBack();
    await waitUntil(
      tester,
      () => find.byKey(const Key('run-transcription')).evaluate().isEmpty,
      timeout: const Duration(seconds: 10),
      what: 'Ende der Rückwärts-Animation',
    );
    expect(find.byKey(const Key('transcription-running')), findsOneWidget,
        reason: 'der Lauf gehört nicht der Seite');

    await waitUntil(
      tester,
      () => container.read(transcriptionRunProvider) is TranscriptionFinished,
      what: 'Ende des Whisper-Laufs',
    );
    expect(find.byKey(const Key('transcription-finished')), findsOneWidget,
        reason: 'die Fertig-Meldung muss auf den Nutzer warten, nicht umgekehrt');

    final run = container.read(transcriptionRunProvider) as TranscriptionFinished;
    final result = run.result!;
    // ignore: avoid_print
    print('LAUF: ${run.duration.inSeconds} s, ${result.transcribed} Segmente, '
        '${result.failed} Fehler, betroffene Aufnahmen: '
        '${result.affectedRecordings.map((r) => r.value).join(", ")}');
    expect(result.transcribed, 2);
    expect(result.affectedRecordings.map((r) => r.value).toSet(), {'r1', 'r2'});

    // Die erste Aufnahme: echtes Transkript, echte Sätze.
    await openRecording(tester, 'r1');
    expect(find.text('Noch kein Transkript vorhanden.'), findsNothing,
        reason: 'genau hier stand der Fehler: Sätze in der Datenbank, leere '
            'Anzeige bis zum Neustart');

    // Und die zweite, die derselbe Lauf miterfasst hat.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openRecording(tester, 'r2');
    expect(find.text('Noch kein Transkript vorhanden.'), findsNothing,
        reason: '`drain()` arbeitet global — auffrischen muss es das auch');

    // Das Diagnose-Panel an echten Zahlen (Punkt 3).
    await tester.tap(find.byKey(const Key('toggle-diagnostics')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diagnostics-panel')), findsOneWidget);

    final d = await container
        .read(transcriptionDiagnosisProvider(const RecordingId('r2')).future);
    // ignore: avoid_print
    print('DIAGNOSE r2: ${d.segments} Segmente rein, ${d.transcribed} '
        'transkribiert, ${d.withoutSpeech} ohne erkannte Sprache · '
        'Audio ${d.audioMs} ms, Sprache ${d.speechMs} ms '
        '(${(d.speechRatio * 100).round()} %) · ${d.sentences} Sätze, '
        'Modell ${d.models.join(", ")}');
    expect(d.segments, 1);
    expect(d.audioMs, 8000);
    expect(d.models, isNotEmpty,
        reason: 'das benutzte Modell gehört in die Diagnose');
  }, timeout: const Timeout(Duration(minutes: 10)));

  testWidgets('REAL: zwei Aufnahmen kurz hintereinander beendet — beide werden '
      'nacheinander transkribiert, in EINEM Lauf', (tester) async {
    // Der Alltagsfall, den der Auto-Start erst möglich macht: zweimal
    // hintereinander aufnehmen. Zu prüfen ist nicht nur, dass beide Transkripte
    // entstehen, sondern dass daraus **kein zweiter Lauf** wird — die
    // Modell-Sperre verlangt Sequenz (Invariante 1).
    final phases = <String>[];

    // **Ein** Container für beide Aufnahmen — so wie die App genau einen
    // ProviderScope hat. Zwei Container wären zwei Run-Controller und zwei
    // Modell-Sperren; der Test bewiese dann das Gegenteil dessen, was er soll.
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
      // Nur die Wartezeit ist gekürzt, nicht der Weg: Der Start läuft auch
      // hier über den Timer. Zehn Sekunden je Aufnahme wären reine Laufzeit.
      autoStartDelayProvider.overrideWithValue(const Duration(seconds: 3)),
      recordingControllerProvider.overrideWith((ref, id) {
        final c = AudioRecordingController(
          audioDir: ref.watch(configProvider).audioDirFor(id),
          source: FfmpegPcmSource(), // echtes Mikrofon
          encoder: const FfmpegOpusEncoder(),
          segmentRepository: ref.watch(segmentRepositoryProvider),
          recordingId: id,
          segmentDuration: const Duration(seconds: 2),
        );
        ref.onDispose(c.dispose);
        return c;
      }),
    ]);
    addTearDown(container.dispose);

    container.listen(transcriptionRunProvider, (_, next) {
      phases.add(switch (next) {
        TranscriptionIdle() => 'idle',
        TranscriptionScheduled() => 'geplant',
        TranscriptionRunning() => 'läuft',
        TranscriptionFinished() => 'fertig',
      });
    });

    Future<void> pumpRecordingPage(int run) async {
      // Eigener Key je Durchgang, sonst hielte Flutter den State der ersten
      // Seite fest und der Startknopf wäre gar nicht mehr da.
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: RecordingPage(key: ValueKey('run$run'), project: project),
        ),
      ));
      await tester.pumpAndSettle();
    }

    for (var run = 0; run < 2; run++) {
      await pumpRecordingPage(run);
      await tester.tap(find.byKey(const Key('start-recording')));
      await tester.pump();
      await realTime(tester, const Duration(seconds: 5));
      await tester.tap(find.byKey(const Key('stop-recording')));
      await realTime(tester, const Duration(seconds: 2));

      if (run == 0) {
        // Die Frist ist sichtbar und aufschiebbar — hier wird sie nicht genutzt.
        expect(find.byKey(const Key('auto-transcription-notice')), findsOneWidget,
            reason: 'automatisch ja, aber nicht heimlich');
      }
    }

    await waitUntil(
      tester,
      () => container.read(transcriptionRunProvider) is TranscriptionFinished,
      what: 'Ende des automatisch gestarteten Laufs',
    );

    // ignore: avoid_print
    print('PHASEN: ${phases.join(" → ")}');

    // Beide Aufnahmen sind durch — und zwar über den Auto-Start, nicht über den
    // manuellen Knopf: Der wurde in diesem Test nie angefasst.
    final rows = await db.customSelect('SELECT id FROM recordings').get();
    expect(rows, hasLength(2));
    for (final r in rows) {
      final id = r.read<String>('id');
      final segs = (await DriftSegmentRepository(db)
              .byRecording(RecordingId(id)))
          .valueOrNull!;
      expect(segs, isNotEmpty, reason: 'jede Aufnahme hat Segmente');
      expect(
        segs.every(
            (s) => s.transcriptionStatus == TranscriptionStatus.transcribed),
        isTrue,
        reason: 'beide Aufnahmen müssen abgearbeitet sein — die zweite endete, '
            'während die erste noch lief',
      );
    }

    final finished =
        container.read(transcriptionRunProvider) as TranscriptionFinished;
    expect(finished.result!.affectedRecordings, hasLength(2),
        reason: 'ein Lauf, beide Aufnahmen');
    expect(phases.where((p) => p == 'fertig'), hasLength(1),
        reason: 'zwei Läufe hintereinander wären zwei Modell-Ladungen — genau '
            'das schließt die sequenzielle Sperre aus');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
