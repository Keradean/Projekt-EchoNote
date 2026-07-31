/// Aufnahme umbenennen (5.1) — Anzeigename, nicht Speicherort.
///
/// Zwei Dinge, die dieser Test auseinanderhält, weil sie in der Oberfläche
/// gleich aussehen: dass der Name **angezeigt** wird und dass er **gespeichert**
/// ist. Der zweite Teil wird deshalb gegen eine **neue Datenbankverbindung**
/// geprüft — ein Wert, der nur im Seiten-State steht, überlebt das nicht.
///
/// Und der Kern der Trennung: Nach dem Umbenennen müssen Segmentpfade,
/// `audio_ref` und der Ordner der Aufnahme unverändert sein. Wäre der Name Teil
/// des Speicherorts, würde jeder Tippfehler das Audio unauffindbar machen.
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

const _recording = RecordingId('rec-1753999000');
const _project = ProjectId('p1');

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late ProviderContainer container;
  late String dbPath;

  /// Der Vorgabename, wie ihn `startRecordingProvider` vergibt.
  final startedAt = DateTime(2026, 7, 30, 22, 56);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_rename_');
    dbPath = '${tmp.path}/echonote.sqlite';
    db = EchoNoteDatabase(NativeDatabase(File(dbPath)));

    await DriftProjectRepository(db).create(Project(
      id: _project,
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: _recording,
      projectId: _project,
      title: defaultRecordingTitle(startedAt),
      startedAt: startedAt,
      endedAt: DateTime(2026, 7, 30, 23, 5),
      durationMs: 539000,
      status: RecordingStatus.done,
    ));
    // Ein Segment mit Satz und audio_ref — daran wird geprüft, dass das
    // Umbenennen den Speicherpfad nicht berührt.
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: _recording,
      index: 1,
      filePath: '${tmp.path}/audio/${_recording.value}/part_0001.opus',
      startMs: 0,
      endMs: 300000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    await DriftTranscriptRepository(db).upsertSentences([
      const TranscriptSentence(
        id: SentenceId('x1'),
        recordingId: _recording,
        segmentId: SegmentId('s1'),
        text: 'Das Zeitquantum verlangt Präzision.',
        startMs: 1000,
        endMs: 4000,
        confidence: 0.94,
        audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 1000),
      ),
    ]);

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

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project-p1')));
    await tester.pumpAndSettle();
  }

  Future<void> renameVia(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(Key('recording-menu-${_recording.value}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Umbenennen …'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('rename-recording-name')), name);
    await tester.tap(find.byKey(const Key('rename-recording-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('das Kontextmenü der Aufnahme trägt: umbenennen ändert die Anzeige',
      (tester) async {
    await pumpApp(tester);
    expect(find.text(defaultRecordingTitle(startedAt)), findsOneWidget);

    await renameVia(tester, 'Vorlesung 3 — Halbleiter');

    expect(find.text('Vorlesung 3 — Halbleiter'), findsOneWidget);
    expect(find.text(defaultRecordingTitle(startedAt)), findsNothing);
  });

  testWidgets('der Name überlebt eine NEUE Datenbankverbindung', (tester) async {
    await pumpApp(tester);
    await renameVia(tester, 'Vorlesung 3 — Halbleiter');
    await db.close();

    // „Programmneustart": frische Verbindung auf dieselbe Datei. Ein Wert, der
    // nur in der Seite lebte, wäre hier weg.
    final wieder = EchoNoteDatabase(NativeDatabase(File(dbPath)));
    addTearDown(wieder.close);
    final geladen =
        (await DriftRecordingRepository(wieder).byId(_recording)).valueOrNull!;

    expect(geladen.title, 'Vorlesung 3 — Halbleiter');
    // Und alles andere steht noch: `upsert` schreibt die ganze Zeile.
    expect(geladen.startedAt, startedAt);
    expect(geladen.durationMs, 539000);
    expect(geladen.status, RecordingStatus.done);
    expect(geladen.endedAt, isNotNull);
    expect(geladen.projectId, _project);
  });

  testWidgets('SPEICHERORT bleibt unberührt: Pfade, audio_ref und Suche',
      (tester) async {
    final vorher = (await DriftSegmentRepository(db).byRecording(_recording))
        .valueOrNull!
        .single;

    await pumpApp(tester);
    await renameVia(tester, 'Ein völlig anderer Name');

    final nachher = (await DriftSegmentRepository(db).byRecording(_recording))
        .valueOrNull!
        .single;
    expect(nachher.filePath, vorher.filePath,
        reason: 'der Ordner heißt nach der ID, nicht nach dem Namen');
    expect(nachher.filePath, contains('/${_recording.value}/'));

    final satz = (await DriftTranscriptRepository(db).byRecording(_recording))
        .valueOrNull!
        .single;
    expect(satz.audioRef.segmentId.value, 's1');
    expect(satz.audioRef.offsetMs, 1000,
        reason: 'der Sprung zur Originalstelle darf sich nicht verschieben');

    // Und die Suche findet den Satz weiterhin — die Indizes kennen den Namen
    // gar nicht, aber ein zerschossener Schreibpfad fiele hier auf.
    final treffer =
        (await DriftTranscriptRepository(db).search('Zeitquantum')).valueOrNull!;
    expect(treffer, hasLength(1));
    expect(treffer.single.sentenceId.value, 'x1');
  });

  testWidgets('leerer Name fällt auf den Zeitstempel-Standard zurück',
      (tester) async {
    await pumpApp(tester);
    await renameVia(tester, 'Zwischenname');
    expect(find.text('Zwischenname'), findsOneWidget);

    await renameVia(tester, '   ');

    // Nicht „namenlos" und nicht „Zwischenname", sondern der Vorgabename —
    // eine Zeile ohne Beschriftung wäre in der Liste nicht zuzuordnen.
    expect(find.text(defaultRecordingTitle(startedAt)), findsOneWidget);
    final geladen =
        (await DriftRecordingRepository(db).byId(_recording)).valueOrNull!;
    expect(geladen.title, defaultRecordingTitle(startedAt));
  });

  testWidgets('Abbrechen ist nicht dasselbe wie ein leerer Name',
      (tester) async {
    await pumpApp(tester);
    await renameVia(tester, 'Bleibt so');

    await tester.tap(find.byKey(Key('recording-menu-${_recording.value}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Umbenennen …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('rename-recording-name')), '');
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(find.text('Bleibt so'), findsOneWidget,
        reason: 'ein Abbruch darf nichts ändern — auch nicht auf den Standard '
            'zurücksetzen');
  });
}
