/// Aufnahme in ein anderes Projekt verschieben (5.3).
///
/// Die riskanteste der drei Verwaltungs-Aktionen, weil sie als einzige nicht auf
/// der bewährten Lösch-Kaskade aufsetzt. Geprüft wird deshalb weniger die
/// sichtbare Zuordnung als das, was dabei **nicht** passieren darf: Kein Beleg
/// darf ins Leere zeigen, keine Zeitachse sich verschieben, keine Datei sich
/// bewegen.
///
/// Der Kern der Sache in einem Satz: Die Projektzugehörigkeit steht
/// ausschließlich in `recordings.project_id`; alles darunter hängt an der
/// Aufnahme-ID. Verschieben ist deshalb ein Feld-Update — diese Tests halten
/// genau das fest, damit es beim nächsten Schema-Schritt nicht unbemerkt
/// aufhört zu stimmen.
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
        DriftSegmentRepository,
        DriftSummaryRepository,
        DriftTranscriptRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _quelle = ProjectId('p-quelle');
const _ziel = ProjectId('p-ziel');
const _rec = RecordingId('rec-wandert');
const _bleibt = RecordingId('rec-bleibt');

/// Whisper-Ersatz mit Handbremse — für die Naht „verschieben während ein Lauf
/// die Aufnahme verarbeitet".
final class _GatedEngine implements TranscriptionEngine {
  final _gates = <String, Completer<void>>{};
  final seen = <String>[];
  bool _open = false;

  void openAll() {
    _open = true;
    for (final g in _gates.values) {
      if (!g.isCompleted) g.complete();
    }
  }

  @override
  Stream<TranscriptSentence> transcribe(TranscribeRequest req) async* {
    seen.add(req.segmentId!.value);
    if (!_open) {
      await _gates.putIfAbsent(req.segmentId!.value, Completer<void>.new).future;
    }
    yield TranscriptSentence(
      id: SentenceId('${req.segmentId!.value}_neu'),
      recordingId: req.recordingId!,
      segmentId: req.segmentId!,
      text: 'Frisch transkribiert.',
      startMs: req.segmentStartMs,
      endMs: req.segmentStartMs + 2000,
      confidence: 0.9,
      audioRef: AudioRef(segmentId: req.segmentId!, offsetMs: 0),
    );
  }
}

void main() {
  late Directory tmp;
  late EchoNoteDatabase db;
  late ProviderContainer container;
  late String audioPath;

  Future<Recording> load(RecordingId id) async =>
      (await DriftRecordingRepository(db).byId(id)).valueOrNull!;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_move_');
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

    // Die wandernde Aufnahme: echte Datei, Transkript, Zusammenfassung samt
    // Belegkette — alles, was beim Verschieben zerreißen könnte.
    final dir = Directory('${tmp.path}/audio/${_rec.value}')
      ..createSync(recursive: true);
    audioPath = '${dir.path}/part_0001.opus';
    File(audioPath).writeAsBytesSync(List<int>.filled(4096, 3));

    await DriftRecordingRepository(db).upsert(Recording(
      id: _rec,
      projectId: _quelle,
      title: 'Sitzung 3 — Scheduling',
      startedAt: DateTime(2026, 7, 30, 10),
      endedAt: DateTime(2026, 7, 30, 10, 5),
      durationMs: 300000,
      status: RecordingStatus.done,
    ));
    await DriftSegmentRepository(db).upsert(Segment(
      id: const SegmentId('s1'),
      recordingId: _rec,
      index: 1,
      filePath: audioPath,
      startMs: 0,
      endMs: 300000,
      finalized: true,
      transcriptionStatus: TranscriptionStatus.transcribed,
    ));
    const satz = TranscriptSentence(
      id: SentenceId('x1'),
      recordingId: _rec,
      segmentId: SegmentId('s1'),
      text: 'Das Zeitquantum verlangt Präzision.',
      startMs: 61500,
      endMs: 65000,
      confidence: 0.94,
      audioRef: AudioRef(segmentId: SegmentId('s1'), offsetMs: 61500),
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

    // Eine zweite Aufnahme im Quellprojekt — sie darf sich nicht mitbewegen.
    await DriftRecordingRepository(db).upsert(Recording(
      id: _bleibt,
      projectId: _quelle,
      title: 'Sitzung 4 — Seitenersetzung',
      startedAt: DateTime(2026, 7, 31, 10),
      status: RecordingStatus.done,
    ));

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

  group('Datenseite', () {
    test('verschiebt die Zuordnung — und NICHTS sonst', () async {
      final vorher = await load(_rec);
      final segVorher =
          (await DriftSegmentRepository(db).byRecording(_rec)).valueOrNull!;
      final satzVorher =
          (await DriftTranscriptRepository(db).byRecording(_rec)).valueOrNull!;

      final bewegt =
          (await container.read(moveRecordingProvider)(vorher, _ziel))
              .valueOrNull!;
      expect(bewegt.projectId, _ziel);

      final nachher = await load(_rec);
      expect(nachher.projectId, _ziel);

      // Alles andere an der Aufnahme steht unverändert — `upsert` schreibt die
      // ganze Zeile, ein Feldverlust wäre hier still.
      expect(nachher.id, vorher.id);
      expect(nachher.title, vorher.title);
      expect(nachher.startedAt, vorher.startedAt);
      expect(nachher.endedAt, vorher.endedAt);
      expect(nachher.durationMs, vorher.durationMs);
      expect(nachher.status, vorher.status);

      // Segmente: derselbe Pfad, dieselbe Zeitachse.
      final segNachher =
          (await DriftSegmentRepository(db).byRecording(_rec)).valueOrNull!;
      expect(segNachher.single.filePath, segVorher.single.filePath);
      expect(segNachher.single.startMs, segVorher.single.startMs);
      expect(segNachher.single.endMs, segVorher.single.endMs);
      expect(File(audioPath).existsSync(), isTrue,
          reason: 'die Datei liegt unter der Aufnahme, nicht unter dem Projekt');
      expect(Directory('${tmp.path}/audio/${_rec.value}').existsSync(), isTrue);

      // Sätze: derselbe audio_ref, dieselben Zeitstempel.
      final satzNachher =
          (await DriftTranscriptRepository(db).byRecording(_rec)).valueOrNull!;
      expect(satzNachher.single.audioRef.segmentId,
          satzVorher.single.audioRef.segmentId);
      expect(satzNachher.single.audioRef.offsetMs, 61500);
      expect(satzNachher.single.startMs, 61500);

      // Die zweite Aufnahme bleibt, wo sie war.
      expect((await load(_bleibt)).projectId, _quelle);
    });

    test('die Belegkette der Zusammenfassung löst weiterhin auf', () async {
      await container.read(moveRecordingProvider)(await load(_rec), _ziel);

      final summary =
          (await DriftSummaryRepository(db).byRecording(_rec)).valueOrNull!;
      final beleg = summary.result.accepted.single.sources.single;

      expect(beleg.id.value, 'x1');
      expect(beleg.text, 'Das Zeitquantum verlangt Präzision.');
      expect(beleg.audioRef.segmentId.value, 's1');
      expect(beleg.audioRef.offsetMs, 61500,
          reason: 'ein Beleg, der nach dem Verschieben woanders hinzeigt, wäre '
              'schlimmer als gar keiner');
      // Der Beleg zeigt auf eine Datei, die es gibt.
      final seg = (await DriftSegmentRepository(db).byRecording(_rec))
          .valueOrNull!
          .single;
      expect(File(seg.filePath).existsSync(), isTrue);
    });

    test('die Suche ist global — der Treffer bleibt derselbe', () async {
      // Die FTS-Tabellen kennen weder Projekt noch Aufnahme, nur `sentence_id`.
      // Es gibt hier also nichts nachzuziehen; geprüft wird, dass das auch so
      // bleibt.
      final vorher =
          (await DriftTranscriptRepository(db).search('Zeitquantum')).valueOrNull!;
      await container.read(moveRecordingProvider)(await load(_rec), _ziel);
      final nachher =
          (await DriftTranscriptRepository(db).search('Zeitquantum')).valueOrNull!;

      expect(nachher, hasLength(1));
      expect(nachher.single.sentenceId, vorher.single.sentenceId);
      expect(nachher.single.recordingId, _rec);
      expect(nachher.single.audioRef.offsetMs, vorher.single.audioRef.offsetMs);
    });

    test('Verschieben auf dasselbe Projekt ist ein No-Op', () async {
      final r = await container.read(moveRecordingProvider)(
          await load(_rec), _quelle);
      expect(r.valueOrNull!.projectId, _quelle);
    });

    test('ein Projekt, das es nicht gibt, wird abgewiesen', () async {
      // Der Fremdschlüssel prüft das — hier wird keine Waise erzeugt.
      final r = await container.read(moveRecordingProvider)(
          await load(_rec), const ProjectId('gibt-es-nicht'));
      expect(r.isErr, isTrue);
      expect((await load(_rec)).projectId, _quelle,
          reason: 'ein gescheitertes Verschieben darf nichts verändern');
    });
  });

  group('Verschieben WÄHREND ein Transkriptionslauf sie verarbeitet', () {
    testWidgets('Lauf und Verschieben kommen sich nicht ins Gehege',
        (tester) async {
      await tester.runAsync(() async {
        // Segment wieder offen, damit der Lauf es anfasst.
        final seg =
            (await DriftSegmentRepository(db).byRecording(_rec)).valueOrNull!.single;
        await DriftSegmentRepository(db).upsert(
          seg.copyWith(transcriptionStatus: TranscriptionStatus.pending),
        );

        final engine = _GatedEngine();
        final live = ProviderContainer(overrides: [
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
        addTearDown(live.dispose);

        final run = live.read(transcriptionRunProvider.notifier).start();
        while (engine.seen.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        // Mitten im Lauf verschieben.
        final moved =
            await live.read(moveRecordingProvider)(await load(_rec), _ziel);
        expect(moved.isOk, isTrue);

        engine.openAll();
        await run;

        // Der Lauf ist ordentlich fertig geworden …
        expect(live.read(transcriptionRunProvider), isA<TranscriptionFinished>());
        final fertig =
            live.read(transcriptionRunProvider) as TranscriptionFinished;
        expect(fertig.result!.transcribed, 1);

        // … das Segment wurde transkribiert …
        final danach =
            (await DriftSegmentRepository(db).byRecording(_rec)).valueOrNull!.single;
        expect(danach.transcriptionStatus, TranscriptionStatus.transcribed);

        // … und das Verschieben hat gehalten. Die Queue schreibt Segmente und
        // Sätze, nie die Aufnahmezeile — sie kann die Zuordnung also nicht
        // überschreiben.
        expect((await load(_rec)).projectId, _ziel,
            reason: 'der laufende Lauf darf das Verschieben nicht zurückdrehen');
      });
    });
  });

  group('Oberfläche', () {
  /// Zieht wie eine **echte Maus**: viele kleine Bewegungen statt eines Sprungs.
  ///
  /// Der Unterschied ist nicht kosmetisch. Ein einzelnes `moveTo` legt die
  /// ganze Strecke in **einem** Zeigerereignis zurück; eine Maus liefert
  /// Dutzende. Beides landet in der Gestenarena verschieden — ein Zug, den ein
  /// Scroll- oder Tipp-Erkenner schluckt, kann als Einzelsprung trotzdem
  /// durchgehen. Ein Test, der nur springt, prüft also eine Geste, die im
  /// Gebrauch nie vorkommt.
  ///
  /// Anlass ist ein gemeldeter „Drag & Drop geht nicht" (31.07.), bei dem sich
  /// am Ende ein veralteter Release-Build als Ursache herausstellte — die
  /// Sonde, die das ausschloss, ist hier als Regressionstest geblieben.
  Future<void> ziehSchrittweise(
    WidgetTester tester,
    TestGesture gesture,
    Offset von,
    Offset nach, {
    int schritte = 20,
  }) async {
    final dx = (nach.dx - von.dx) / schritte;
    final dy = (nach.dy - von.dy) / schritte;
    for (var i = 0; i < schritte; i++) {
      await gesture.moveBy(Offset(dx, dy));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Hängt das Feedback-Widget am Zeiger? Dann hat der `Draggable` die Geste
  /// bekommen — und nicht der Scroll-Erkenner der Liste darunter.
  bool zugLaeuft(WidgetTester tester) =>
      tester
          .widgetList(find.descendant(
            of: find.byType(Overlay),
            matching: find.text('Sitzung 3 — Scheduling'),
          ))
          .length >
      1;

    Future<void> pumpApp(WidgetTester tester) async {
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProjectsPage()),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('project-${_quelle.value}')));
      await tester.pumpAndSettle();
    }

    testWidgets('über das Kontextmenü', (tester) async {
      await pumpApp(tester);
      expect(find.byKey(Key('recording-${_rec.value}')), findsOneWidget);

      await tester.tap(find.byKey(Key('recording-menu-${_rec.value}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('In anderes Projekt verschieben …'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('move-recording')), findsOneWidget);
      // Das eigene Projekt steht nicht zur Auswahl.
      expect(find.byKey(Key('move-target-${_quelle.value}')), findsNothing);
      expect(find.textContaining('Aufnahmedateien werden nicht verschoben'),
          findsOneWidget);

      await tester.tap(find.byKey(Key('move-target-${_ziel.value}')));
      await tester.pumpAndSettle();

      // Aus dem Quellprojekt verschwunden …
      expect(find.byKey(Key('recording-${_rec.value}')), findsNothing);
      expect(find.byKey(Key('recording-${_bleibt.value}')), findsOneWidget);

      // … und im Zielprojekt aufgetaucht.
      await tester.tap(find.byKey(Key('project-${_ziel.value}')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('recording-${_rec.value}')), findsOneWidget);
    });

    testWidgets('per Ziehen auf das andere Projekt', (tester) async {
      await pumpApp(tester);

      final griff = tester.getCenter(find.byKey(Key('drag-${_rec.value}')));
      final ziel =
          tester.getCenter(find.byKey(Key('drop-project-${_ziel.value}')));

      final gesture =
          await tester.startGesture(griff, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));
      await ziehSchrittweise(tester, gesture, griff, ziel);

      // Erst prüfen, DASS gezogen wird — sonst wäre unten nur belegt, dass am
      // Ende die richtige Zuordnung dasteht, nicht dass das Ziehen sie bewirkt.
      expect(zugLaeuft(tester), isTrue,
          reason: 'der Draggable muss die Geste bekommen, nicht die Liste');

      await gesture.up();
      await tester.pumpAndSettle();

      expect((await load(_rec)).projectId, _ziel,
          reason: 'das Ziehen muss dieselbe Aktion auslösen wie das Menü');
      expect(find.byKey(Key('recording-${_rec.value}')), findsNothing);
    });

    testWidgets('die Ablagefläche leuchtet nur beim FREMDEN Projekt auf',
        (tester) async {
      // Der sichtbare Teil der Sperre. Am Ergebnis lässt er sich nicht prüfen:
      // Das Verschieben auf dasselbe Projekt fängt der Provider ohnehin als
      // No-Op ab. Was hier auf dem Spiel steht, ist die Rückmeldung — eine
      // Fläche, die „ich nehme das an" signalisiert und dann nichts tut.
      await pumpApp(tester);
      final scheme = Theme.of(tester.element(find.byType(ProjectsPage)))
          .colorScheme
          .primaryContainer;

      Color? flaeche(ProjectId p) => tester
          .widgetList<Material>(find.descendant(
            of: find.byKey(Key('drop-project-${p.value}')),
            matching: find.byType(Material),
          ))
          .first
          .color;

      final griff = tester.getCenter(find.byKey(Key('drag-${_rec.value}')));
      final fremd = tester.getCenter(find.text('Rechnerarchitektur'));
      final eigen = tester.getCenter(find.text('Betriebssysteme'));

      final gesture =
          await tester.startGesture(griff, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));

      await ziehSchrittweise(tester, gesture, griff, fremd);
      expect(flaeche(_ziel), scheme, reason: 'fremdes Projekt: nimmt an');

      await ziehSchrittweise(tester, gesture, fremd, eigen);
      expect(flaeche(_quelle), isNot(scheme),
          reason: 'eigenes Projekt: darf nicht so tun, als nähme es etwas an');

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('auf das eigene Projekt ziehen ändert nichts', (tester) async {
      await pumpApp(tester);

      final griff = tester.getCenter(find.byKey(Key('drag-${_rec.value}')));
      // Auf die Überschrift des EIGENEN Projekts zielen: Die Ablagefläche
      // umfasst auch die aufgeklappten Aufnahmen darunter, und dort zu landen
      // hieße, auf sich selbst zu zeigen statt auf das Projekt.
      final ziel = tester.getCenter(find.text('Betriebssysteme'));

      final gesture =
          await tester.startGesture(griff, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));
      await ziehSchrittweise(tester, gesture, griff, ziel);
      await gesture.up();
      await tester.pumpAndSettle();

      expect((await load(_rec)).projectId, _quelle);
      expect(find.byKey(Key('recording-${_rec.value}')), findsOneWidget);
    });
  });
}
