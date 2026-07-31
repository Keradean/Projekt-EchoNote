/// Der Transkriptionslauf überlebt den Seitenwechsel (Punkt 2).
///
/// Anlass ist ein Fehler aus dem ersten echten Gebrauch, nicht eine Vermutung:
/// Ein 9-Minuten-Transkript entstand vollständig und wurde nie angezeigt, weil
/// die Fortsetzung nach `await` an einer Seite hing, die es zu dem Zeitpunkt
/// nicht mehr gab (`docs/BEFUND-transkript-anzeige.md`). Geprüft wird deshalb
/// genau diese Bewegung — starten, weggehen, zurückkommen — und nicht nur, dass
/// ein Lauf ein Ergebnis liefert.
///
/// Echte Datenbank, echte Repositories, echte Queue; unecht ist nur Whisper
/// selbst (ein Modelllauf gehört nicht in einen Widget-Test).
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/projects_page.dart';
import 'package:echonote/transcription_run.dart';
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

/// Whisper-Ersatz mit Handbremse: Der Lauf hält an, bis der Test ihn freigibt.
/// So lässt sich die Zeit *während* des Laufs überhaupt beobachten.
final class _GatedEngine implements TranscriptionEngine {
  final gate = Completer<void>();
  final seen = <String>[];

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    seen.add(req.segmentId!.value);
    await gate.future;
    yield TranscriptSentence(
      id: SentenceId('${req.segmentId!.value}_0'),
      recordingId: req.recordingId!,
      segmentId: req.segmentId!,
      text: 'Satz aus ${req.segmentId!.value}.',
      startMs: req.segmentStartMs,
      endMs: req.segmentStartMs + 3000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: req.segmentId!, offsetMs: 0),
    );
  }
}

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late _GatedEngine engine;
  late ProviderContainer container;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_run_');
    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    engine = _GatedEngine();

    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    // Zwei Aufnahmen mit je einem offenen Segment: `drain()` arbeitet global,
    // ein Lauf erfasst also beide.
    for (final (rec, seg) in const [('r1', 's1'), ('r2', 's2')]) {
      await DriftRecordingRepository(db).upsert(Recording(
        id: RecordingId(rec),
        projectId: const ProjectId('p1'),
        title: 'Aufnahme $rec',
        startedAt: DateTime(2026),
      ));
      await DriftSegmentRepository(db).upsert(Segment(
        id: SegmentId(seg),
        recordingId: RecordingId(rec),
        index: 1,
        filePath: '${tmp.path}/$rec/part_0001.opus',
        startMs: 0,
        endMs: 300000,
        finalized: true,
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
      transcriptionEngineProvider.overrideWithValue(engine),
    ]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// Treibt beide Uhren abwechselnd voran.
  ///
  /// `pumpAndSettle` ist hier aus zwei Gründen unbrauchbar: Der Indikator tickt
  /// im Sekundentakt (die verstrichene Zeit ist die einzige ehrliche
  /// Fortschrittsangabe), es kommt also nie zur Ruhe — und der Lauf wechselt
  /// ständig zwischen der künstlichen Zeit des Tests und echter Arbeit in
  /// SQLite. `pump` allein treibt nur die eine Seite, `runAsync` nur die andere.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();
  }

  /// Öffnet die Aufnahme über den echten Weg: Projekt aufklappen, antippen.
  Future<void> openRecording(WidgetTester tester, String id) async {
    if (find.byKey(Key('recording-$id')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('project-p1')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(Key('recording-$id')));
    await tester.pumpAndSettle();
  }

  testWidgets('starten, WÄHREND des Laufs weggehen, zurückkommen: der Lauf '
      'läuft weiter und das Transkript ist danach da', (tester) async {
    await pumpApp(tester);
    await openRecording(tester, 'r1');
    expect(find.text('Noch kein Transkript vorhanden.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('run-transcription')));
    await tester.pump();

    // Sichtbar laufend — statt einer Snackbar, die nach Sekunden verschwindet.
    expect(find.byKey(const Key('transcription-running')), findsOneWidget);
    expect(find.byKey(const Key('transcription-running-hint')), findsOneWidget);

    // Die Bewegung, an der es zerbrach: zurück zur Übersicht, mitten im Lauf.
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('transcription-running')), findsOneWidget,
        reason: 'der Lauf gehört nicht der Seite — er muss auch dann sichtbar '
            'bleiben, wenn die Seite weg ist');

    // Whisper "wird fertig", während die Seite nicht existiert. Genau hier lief
    // vorher `ref.invalidate` gegen ein entsorgtes Widget und warf.
    // `runAsync`, weil hinter dem Gate echte Arbeit liegt (SQLite-Schreibvorgänge):
    // Die künstliche Zeit von `pump` treibt sie nicht voran.
    await tester.runAsync(() async {
      engine.gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);

    expect(find.byKey(const Key('transcription-finished')), findsOneWidget,
        reason: 'die Fertig-Meldung darf nicht verpassbar sein');
    expect(engine.seen, ['s1', 's2']);

    await openRecording(tester, 'r1');
    expect(find.textContaining('Satz aus s1.'), findsOneWidget);
  });

  testWidgets('das Ergebnis erreicht die geöffnete Seite ohne Zutun',
      (tester) async {
    // Der zweite Fall: Die Seite bleibt offen. Dann hilft kein Neuaufbau beim
    // Zurückkommen — sie muss aktiv aufgefrischt werden.
    await pumpApp(tester);
    await openRecording(tester, 'r1');
    await tester.tap(find.byKey(const Key('run-transcription')));
    await tester.pump();

    // `runAsync`, weil hinter dem Gate echte Arbeit liegt (SQLite-Schreibvorgänge):
    // Die künstliche Zeit von `pump` treibt sie nicht voran.
    await tester.runAsync(() async {
      engine.gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);

    expect(find.textContaining('Satz aus s1.'), findsOneWidget,
        reason: 'ohne Auffrischen bliebe die offene Seite leer, bis jemand '
            'das Programm neu startet');
  });

  test('ein Lauf frischt ALLE beteiligten Aufnahmen auf, nicht nur eine',
      () async {
    // Ohne Widget, dafür mit dem entscheidenden Detail: Beide Transkripte haben
    // einen aktiven Zuhörer, bleiben also bestehen. Ein Neuaufbau beim
    // Seitenwechsel kann hier nichts kaschieren — auffrischen muss der Lauf.
    final seen = <String, int>{};
    for (final id in const ['r1', 'r2']) {
      container.listen(
        transcriptProvider(RecordingId(id)),
        (_, next) {
          final n = next.valueOrNull?.sentences.length;
          if (n != null) seen[id] = n;
        },
        fireImmediately: true,
      );
    }
    await container.read(transcriptProvider(const RecordingId('r1')).future);
    await container.read(transcriptProvider(const RecordingId('r2')).future);
    expect(seen, {'r1': 0, 'r2': 0});

    engine.gate.complete();
    await container.read(transcriptionRunProvider.notifier).start();
    // Die Auffrischung ist asynchron — dem Provider Zeit zum Nachladen geben.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(seen, {'r1': 1, 'r2': 1},
        reason: '`drain()` arbeitet global; wer nur die geöffnete Aufnahme '
            'auffrischt, lässt die übrigen bis zum Neustart unsichtbar');
  });

  test('ein zweiter Start während des Laufs wird abgewiesen', () async {
    final controller = container.read(transcriptionRunProvider.notifier);
    final first = controller.start();
    await Future<void>.delayed(Duration.zero);
    expect(controller.isRunning, isTrue);

    await controller.start(); // kehrt sofort zurück
    engine.gate.complete();
    await first;

    expect(engine.seen, ['s1', 's2'], reason: 'jedes Segment genau einmal');
    expect(container.read(transcriptionRunProvider), isA<TranscriptionFinished>());
  });
}
