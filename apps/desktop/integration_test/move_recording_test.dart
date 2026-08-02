/// ABNAHME an der **echten App**: Aufnahme in ein anderes Projekt verschieben (5.3).
///
/// Die riskanteste der drei Verwaltungs-Aktionen — deshalb wird hier nicht nur
/// die Zuordnung geprüft, sondern das, was sie kosten könnte: eine echte
/// Opus-Datei, ein Transkript, eine Zusammenfassung mit Belegkette und ein
/// echter Klick-Sprung an die belegte Stelle, **nach** dem Verschieben.
///
/// Die entscheidende Zusage ist eine Negativaussage: **Es wird keine Datei
/// angefasst.** Deshalb merkt sich der Test vorher den Ordnerinhalt samt Größen
/// und vergleicht ihn hinterher.
///
/// Aufruf: `flutter test integration_test/move_recording_test.dart -d linux`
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
        DriftSummaryRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart';

String get _cache => '${Platform.environment['HOME']}/echonote-spike-cache';
const _quelle = ProjectId('p-quelle');
const _ziel = ProjectId('p-ziel');
const _rec = RecordingId('rec-wandert');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Der Sprung zur Originalstelle startet libmpv.
  MediaKit.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;
  late String audioPath;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_moveui_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));

    for (final (id, name) in const [
      (_quelle, 'Betriebssysteme'),
      (_ziel, 'Rechnerarchitektur'),
    ]) {
      await DriftProjectRepository(db).create(Project(
        id: id,
        name: name,
        createdAt: DateTime(2026),
        storagePath: tmp.path,
      ));
    }

    final dir = Directory('${tmp.path}/audio/${_rec.value}')
      ..createSync(recursive: true);
    audioPath = '${dir.path}/part_0001.opus';
    final ff = await Process.run('ffmpeg', [
      '-hide_banner', '-loglevel', 'error', '-y',
      '-ss', '60', '-t', '8', '-i', '$_cache/audio/slice_10min.wav',
      '-ar', '16000', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k', audioPath,
    ]);
    expect(ff.exitCode, 0, reason: 'Testaudio nicht erzeugbar');

    await DriftRecordingRepository(db).upsert(Recording(
      id: _rec,
      projectId: _quelle,
      title: 'Sitzung 3 — Scheduling',
      startedAt: DateTime(2026, 7, 30, 10),
      endedAt: DateTime(2026, 7, 30, 10, 5),
      durationMs: 8000,
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: _rec,
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 8000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    const satz = TranscriptSentence(
      id: SentenceId('x1'),
      recordingId: _rec,
      segmentId: SegmentId('s1'),
      text: 'Das Zeitquantum verlangt Präzision.',
      startMs: 1500,
      endMs: 5000,
      confidence: 0.94,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 1500),
      model: 'whisper-large-v3-turbo',
    );
    await DriftTranscriptRepository(db).upsertSentences([satz]);
    await DriftSummaryRepository(db).upsert(Summary(
      id: const SummaryId('sum1'),
      recordingId: _rec,
      createdAt: DateTime(2026, 7, 30, 11),
      model: 'qwen2.5-7b-instruct-q4',
      result: const GroundingResult(
        accepted: [
          GroundedClaim(
            text: 'Das Zeitquantum verlangt Präzision.',
            sources: [satz],
            isUncertain: false,
          ),
        ],
        rejected: [],
        summaryRejected: false,
      ),
    ));
  });

  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Alle Dateien unter `audio/` mit ihrer Größe — der Vergleichsmaßstab für
  /// „nichts umkopiert".
  Map<String, int> platte() => {
        for (final f in Directory('${tmp.path}/audio')
            .listSync(recursive: true)
            .whereType<File>())
          f.path: f.lengthSync(),
      };

  testWidgets('REAL: verschieben per Ziehen — Zuordnung wandert, KEINE Datei',
      (tester) async {
    final vorher = platte();
    expect(vorher, hasLength(1));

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
    await tester.tap(find.byKey(Key('project-${_quelle.value}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('recording-${_rec.value}')), findsOneWidget);

    // --- Ziehen: von der Aufnahme auf das andere Projekt ---
    //
    // In vielen kleinen Schritten, wie eine echte Maus. Ein einzelnes `moveTo`
    // legt die Strecke in EINEM Zeigerereignis zurück und landet in der
    // Gestenarena anders als ein wirklicher Zug — es prüft eine Bewegung, die
    // im Gebrauch nie vorkommt.
    final griff = tester.getCenter(find.byKey(Key('drag-${_rec.value}')));
    final ziel = tester.getCenter(find.text('Rechnerarchitektur'));
    final gesture =
        await tester.startGesture(griff, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 50));
    const schritte = 20;
    for (var i = 0; i < schritte; i++) {
      await gesture.moveBy(Offset(
        (ziel.dx - griff.dx) / schritte,
        (ziel.dy - griff.dy) / schritte,
      ));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester
          .widgetList(find.descendant(
            of: find.byType(Overlay),
            matching: find.text('Sitzung 3 — Scheduling'),
          ))
          .length,
      greaterThan(1),
      reason: 'der Zug muss beim Draggable liegen, nicht beim Scroll der Liste',
    );
    await gesture.up();
    await tester.pumpAndSettle();

    // --- Zuordnung gewandert ---
    final geladen = (await DriftRecordingRepository(db).byId(_rec)).valueOrNull!;
    expect(geladen.projectId, _ziel);
    expect(find.byKey(Key('recording-${_rec.value}')), findsNothing,
        reason: 'im Quellprojekt darf sie nicht stehen bleiben');

    await tester.tap(find.byKey(Key('project-${_ziel.value}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('recording-${_rec.value}')), findsOneWidget,
        reason: 'im Zielprojekt muss sie auftauchen');

    // --- KEINE Datei bewegt: gleiche Pfade, gleiche Größen ---
    expect(platte(), vorher,
        reason: 'die Audiodateien liegen unter der Aufnahme, nicht unter dem '
            'Projekt — Verschieben ist ein Feld-Update');

    // --- Transkript, Suche und der Sprung tragen unverändert ---
    await tester.tap(find.byKey(Key('recording-${_rec.value}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zeitquantum'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zeitquantum');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zeitquantum'), findsWidgets);
    await tester.tap(find.textContaining('Zeitquantum').last);
    await tester.pumpAndSettle();

    // --- Die Zusammenfassung samt Beleg ist mitgewandert und löst auf ---
    final summary =
        (await DriftSummaryRepository(db).byRecording(_rec)).valueOrNull!;
    final beleg = summary.result.accepted.single.sources.single;
    expect(beleg.audioRef.offsetMs, 1500);
    expect(beleg.audioRef.segmentId.value, 's1');
    expect(File(audioPath).existsSync(), isTrue,
        reason: 'der Beleg zeigt auf eine Datei, die noch am alten Ort liegt');

    // ignore: avoid_print
    print('VERSCHOBEN: ${_rec.value} → ${_ziel.value}; Platte unverändert '
        '(${vorher.length} Datei, ${vorher.values.first} Bytes), Beleg bei '
        '${beleg.audioRef.offsetMs} ms, Sprung und Suche unverändert');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
