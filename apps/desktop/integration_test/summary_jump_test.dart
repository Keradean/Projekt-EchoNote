/// M6(d)-ABNAHME: von der **Aussage** zur **Audiostelle** — an der echten App.
///
/// Kein Fixture-Transkript und kein Fake-Modell: echte Opus-Segmente, echtes
/// whisper.cpp, echtes Qwen-7B, echte SQLite-Datei, echtes libmpv, echte
/// Widgets. Geprüft wird das nutzerseitige Grounding-Versprechen — nicht „das
/// Tor hat etwas angenommen", sondern **an der Stelle, zu der der Klick führt,
/// steht wirklich das, worauf die Aussage sich beruft**.
///
/// Drei Nähte, die nur hier zusammenkommen:
///  1. Zusammenfassung → Beleg → `AudioLocator` (aus **neuem** Kontext; in M4/M5
///     saß hier zweimal ein Fehler, weil Gesamtzeit und Segment-Offset
///     verwechselt werden können, ohne dass etwas abstürzt).
///  2. Die Segmentdatei muss an der **segment-relativen** Position stehen.
///  3. Das Audio dort muss den Quellsatz tatsächlich enthalten. Hören kann ein
///     Test nicht — deshalb schneidet er die angesprungene Stelle heraus und
///     lässt sie **erneut von Whisper lesen**. Das ist der überprüfbare Ersatz
///     fürs Hinhören und zugleich strenger: Er vergleicht Wort für Wort.
///
/// Laufzeit auf der Dev-Maschine: ~10 min Audio transkribieren + ein 7B-Lauf.
/// Aufruf: `flutter test integration_test/summary_jump_test.dart -d linux`
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/summary_view.dart';
import 'package:echonote/transcript_page.dart';
import 'package:echonote/transcript_view.dart';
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
String get _sourceAudio => '$_cache/audio/slice_10min.wav';

/// Sechs Segmente à 95 s aus echtem Vorlesungsaudio — genug Stoff, dass die
/// Zusammenfassung über mehrere Abschnitte laufen kann.
const _segmentCount = 6;
const _segmentSeconds = 95;
const _firstSegmentStartSec = 30;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  late Directory tmp;
  late EchoNoteDatabase db;
  final segmentStartMs = <String, int>{};
  final segmentPath = <String, String>{};

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('echonote_m6d_');
    final audioDir = Directory('${tmp.path}/audio')..createSync(recursive: true);

    db = EchoNoteDatabase(NativeDatabase(File('${tmp.path}/echonote.sqlite')));
    await DriftProjectRepository(db).create(Project(
      id: const ProjectId('p1'),
      name: 'Vorlesung',
      createdAt: DateTime(2026),
      storagePath: tmp.path,
    ));
    await DriftRecordingRepository(db).upsert(Recording(
      id: const RecordingId('r1'),
      projectId: const ProjectId('p1'),
      title: 'Mittelalterliche Philosophie',
      startedAt: DateTime(2026),
    ));

    final segments = DriftSegmentRepository(db);
    for (var i = 0; i < _segmentCount; i++) {
      final path = '${audioDir.path}/part_000${i + 1}.opus';
      final r = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', '${_firstSegmentStartSec + i * _segmentSeconds}',
        '-t', '$_segmentSeconds',
        '-i', _sourceAudio,
        '-ar', '16000', '-ac', '1',
        '-c:a', 'libopus', '-b:a', '24k', '-application', 'voip',
        path,
      ]);
      expect(r.exitCode, 0, reason: 'Testsegment ${i + 1} nicht erzeugbar');

      final id = 's${i + 1}';
      final startMs = i * _segmentSeconds * 1000;
      segmentStartMs[id] = startMs;
      segmentPath[id] = path;
      await segments.upsert(Segment(
        id: SegmentId(id),
        recordingId: const RecordingId('r1'),
        index: i + 1,
        filePath: path,
        startMs: startMs,
        endMs: startMs + _segmentSeconds * 1000,
        finalized: true,
        // Bewusst `pending`: Die Sätze entstehen im Test durch echtes Whisper,
        // nicht durch eingesetzte Fixtures.
      ));
    }
  });

  tearDownAll(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  ProviderContainer? container;

  Future<void> pumpApp(WidgetTester tester) async {
    container = ProviderContainer(overrides: [
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '$_cache/whisper.cpp/build/bin/whisper-cli',
        whisperModel: '$_cache/models/ggml-large-v3-turbo.bin',
        vadModel: '$_cache/models/ggml-silero-v5.1.2.bin',
        llamaBinary: '$_cache/llama.cpp/build/bin/llama-cli',
        llmModel: '$_cache/models/Qwen2.5-7B-Instruct-Q4_K_M.gguf',
      )),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: const MaterialApp(
          home: TranscriptPage(recordingId: RecordingId('r1')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Pumpt, bis [done] zutrifft — für Läufe, die Minuten dauern.
  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() done, {
    required Duration limit,
    required String what,
  }) async {
    final deadline = DateTime.now().add(limit);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (done()) return;
    }
    fail('Zeitüberschreitung: $what (${limit.inMinutes} min)');
  }

  testWidgets(
    'REAL: Klick auf den Beleg einer Aussage landet an der Audiostelle, '
    'die den Satz wirklich enthält',
    (tester) async {
      await pumpApp(tester);

      // --- 1) Echtes Transkript erzeugen (Whisper, über die App-Aktion) ---
      await tester.tap(find.byKey(const Key('run-transcription')));
      await tester.pump();
      await pumpUntil(
        tester,
        () => find.byType(SentenceTile).evaluate().isNotEmpty,
        limit: const Duration(minutes: 15),
        what: 'Transkription der Testsegmente',
      );

      final sentences = (await DriftTranscriptRepository(db)
              .byRecording(const RecordingId('r1')))
          .fold((s) => s, (_) => <TranscriptSentence>[]);
      expect(sentences.length, greaterThan(20),
          reason: 'zu wenig echtes Transkript für eine Zusammenfassung');

      // --- 2) Echte Zusammenfassung (7B, über die App-Aktion) ---
      await tester.tap(find.byKey(const Key('toggle-summary')));
      await tester.pump();
      expect(find.byKey(const Key('summary-running')), findsOneWidget,
          reason: 'der lange Lauf muss angesagt werden, nicht stumm blockieren');

      await pumpUntil(
        tester,
        () => find.byType(SummaryView).evaluate().isNotEmpty,
        limit: const Duration(minutes: 45),
        what: 'Zusammenfassungslauf des 7B-Modells',
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Modell-Sperre: nach dem Lauf darf kein Modell mehr geladen sein.
      expect(container!.read(modelManagerProvider).active, isNull,
          reason: 'sequenzielles Laden — das 7B muss entladen sein');

      // --- 3) Einen Beleg suchen, der NICHT im ersten Segment liegt ---
      // Genau dort schlägt eine verwechselte Zeitachse zu: Im ersten Segment
      // sind Gesamtzeit und Datei-Offset identisch, ein Fehler bliebe unsichtbar.
      final chips = find.byWidgetPredicate(
        (w) => w is ActionChip && w.key is ValueKey<String>,
      );
      expect(chips, findsWidgets,
          reason: 'die Zusammenfassung muss belegte Aussagen enthalten');

      // Vor dem Klick festhalten: Der Sprung schließt die Ansicht wieder.
      final claimCount = chips.evaluate().length;
      final shown = tester
          .widgetList<Text>(find.descendant(
            of: find.byType(SummaryView),
            matching: find.byType(Text),
          ))
          .map((t) => t.data ?? '')
          .where((s) => s.length > 30)
          .toList();

      TranscriptSentence? target;
      Finder? targetChip;
      for (var i = 0; i < chips.evaluate().length; i++) {
        final key =
            (tester.widget<ActionChip>(chips.at(i)).key! as ValueKey<String>)
                .value;
        final id = key.replaceFirst('source-', '');
        final s = sentences.where((x) => x.id.value == id).firstOrNull;
        if (s != null && s.segmentId != const SegmentId('s1')) {
          target = s;
          targetChip = chips.at(i);
          break;
        }
      }
      expect(target, isNotNull,
          reason: 'kein Beleg jenseits des ersten Segments — dieser Lauf könnte '
              'eine verwechselte Zeitachse nicht aufdecken');

      // --- 4) Klick → Sprung ---
      final player = container!.read(audioPlayerProvider);
      await tester.tap(targetChip!, warnIfMissed: false);
      await tester.pump();
      await pumpUntil(
        tester,
        () => player.current.playing,
        limit: const Duration(minutes: 1),
        what: 'Sprung zur Audiostelle',
      );

      final state = player.current;
      expect(state.segmentId, target!.segmentId,
          reason: 'die Datei des Quellsatzes muss geöffnet sein');
      expect(
        state.absoluteMs,
        closeTo(target.startMs, 1500),
        reason: 'Position auf der Gesamtzeitachse. Läge sie um ein Vielfaches '
            'von 95 s daneben, wäre Segment-Offset und Gesamtzeit vertauscht',
      );

      // Der Beleg führt außerdem zurück ins Transkript, an dieselbe Stelle.
      expect(find.byType(TranscriptView), findsOneWidget);

      // --- 5) Gegenprobe am Ton: steht dort wirklich dieser Satz? ---
      final fileOffsetMs =
          state.absoluteMs - segmentStartMs[state.segmentId!.value]!;
      final clip = '${tmp.path}/probe.wav';
      final cut = await Process.run('ffmpeg', [
        '-hide_banner', '-loglevel', 'error', '-y',
        '-ss', (fileOffsetMs / 1000).toStringAsFixed(2),
        '-t', '20',
        '-i', segmentPath[state.segmentId!.value]!,
        '-ar', '16000', '-ac', '1', clip,
      ]);
      expect(cut.exitCode, 0, reason: 'Ausschnitt nicht schneidbar');

      final heard = await Process.run(
        '$_cache/whisper.cpp/build/bin/whisper-cli',
        ['-m', '$_cache/models/ggml-large-v3-turbo.bin',
         '-l', 'de', '-t', '8', '-np', '-nt', clip],
        stdoutEncoding: const SystemEncoding(),
      );
      expect(heard.exitCode, 0);

      final overlap = _wordOverlap(target.text, '${heard.stdout}');
      // ignore: avoid_print
      print('\n=== M6(d) REAL-PFAD ===\n'
          'Transkript:   ${sentences.length} echte Sätze aus $_segmentCount '
          'Segmenten à $_segmentSeconds s\n'
          'Belege:       $claimCount anklickbare Quellen in der Zusammenfassung\n'
          'Angezeigt:\n${shown.map((s) => '  · $s').join('\n')}\n'
          'Geklickt:     Beleg auf Satz "${target.text}"\n'
          '              (${target.segmentId.value}, Gesamtzeit '
          '${target.startMs} ms, Datei-Offset ${target.audioRef.offsetMs} ms)\n'
          'Player:       ${state.segmentId!.value} @ ${state.absoluteMs} ms '
          '(Gesamtzeitachse), Datei-Offset $fileOffsetMs ms\n'
          'Erneut gehört: ${'${heard.stdout}'.trim()}\n');
      expect(
        overlap,
        greaterThan(0.5),
        reason: 'An der angesprungenen Stelle wurde gehört: '
            '"${heard.stdout}"\nErwartet war der Quellsatz: "${target.text}"\n'
            'Überschneidung nur ${(overlap * 100).round()} % — der Sprung führt '
            'nicht zu dem Ton, auf den die Aussage sich beruft.',
      );
      // ignore: avoid_print
      print('AKUSTISCHE GEGENPROBE: ${(overlap * 100).round()} % Wortdeckung '
          'zwischen Quellsatz und erneut gehörtem Ton.');
    },
    timeout: const Timeout(Duration(minutes: 75)),
  );
}

/// Anteil der Inhaltswörter des Quellsatzes, die im erneut gehörten Ton
/// vorkommen. Bewusst grob: Whisper liest denselben Ton nicht zeichengleich,
/// wenn der Ausschnitt anders zugeschnitten ist.
double _wordOverlap(String sentence, String heard) {
  List<String> words(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-zA-ZäöüßÄÖÜ0-9]+'))
      .where((w) => w.length > 3)
      .toList();

  final wanted = words(sentence);
  if (wanted.isEmpty) return 1;
  final got = words(heard).toSet();
  return wanted.where(got.contains).length / wanted.length;
}
