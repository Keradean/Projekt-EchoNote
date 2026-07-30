/// M7: Die Bestätigung vor dem Löschen darf nur versprechen, was eingelöst wird.
library;

import 'dart:io';

import 'package:echonote/config.dart';
import 'package:echonote/di.dart';
import 'package:echonote/projects_page.dart';
import 'package:echonote/recording_page.dart';
import 'package:echonote_database/echonote_database.dart'
    show EchoNoteDatabase, DriftProjectRepository;
import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _project = Project(
  id: const ProjectId('p1'),
  name: 'Mittelalterliche Philosophie',
  createdAt: DateTime(2026, 4),
  storagePath: '/tmp/echonote',
);

final class _FakeExporter implements Exporter {
  String? markdownCalledFor;
  String? jsonCalledFor;

  @override
  Future<Result<String>> exportMarkdown(ProjectId project) async {
    markdownCalledFor = project.value;
    return const Ok('/tmp/echonote/export/philosophie_20260730-1405.md');
  }

  @override
  Future<Result<String>> exportJson(ProjectId project) async {
    jsonCalledFor = project.value;
    return const Ok('/tmp/echonote/export/philosophie_20260730-1405.json');
  }
}

final class _FakeEraser implements ProjectEraser {
  _FakeEraser({this.report});

  int erased = 0;
  final EraseReport? report;

  @override
  Future<Result<ErasePreview>> preview(ProjectId project) async =>
      const Ok(ErasePreview(
        projectName: 'Mittelalterliche Philosophie',
        recordings: 3,
        sentences: 412,
        summaries: 2,
        audioFiles: 7,
        audioBytes: 21 * 1024 * 1024,
      ));

  @override
  Future<Result<EraseReport>> erase(ProjectId project) async {
    erased++;
    return Ok(report ??
        const EraseReport(
          recordings: 3,
          sentences: 412,
          summaries: 2,
          audioFilesDeleted: 7,
        ));
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required Exporter exporter,
  required ProjectEraser eraser,
}) async {
  final container = ProviderContainer(overrides: [
    projectsProvider.overrideWith((ref) async => [_project]),
    recordingsProvider(_project.id).overrideWith((ref) async => [
          Recording(
            id: const RecordingId('r1'),
            projectId: _project.id,
            title: 'Sitzung 3',
            startedAt: DateTime(2026, 4, 15),
          ),
        ]),
    exporterProvider.overrideWithValue(exporter),
    projectEraserProvider.overrideWithValue(eraser),
  ]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: ProjectsPage()),
  ));
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester, String entry) async {
  await tester.tap(find.byKey(const Key('project-menu-p1')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Export schreibt und nennt den Pfad', (tester) async {
    final exporter = _FakeExporter();
    await _pump(tester, exporter: exporter, eraser: _FakeEraser());

    await _openMenu(tester, 'Als Markdown exportieren');

    expect(exporter.markdownCalledFor, 'p1');
    expect(find.textContaining('Exportiert nach'), findsOneWidget);
    expect(find.textContaining('.md'), findsOneWidget,
        reason: 'der Nutzer muss wissen, WO die Datei liegt');
  });

  testWidgets('JSON-Export ist ein eigener Weg', (tester) async {
    final exporter = _FakeExporter();
    await _pump(tester, exporter: exporter, eraser: _FakeEraser());

    await _openMenu(tester, 'Als JSON exportieren');
    expect(exporter.jsonCalledFor, 'p1');
    expect(exporter.markdownCalledFor, isNull);
  });

  testWidgets('LÖSCHEN fragt mit Zahlen nach und verspricht nur „im Programm"',
      (tester) async {
    final eraser = _FakeEraser();
    await _pump(tester, exporter: _FakeExporter(), eraser: eraser);

    await _openMenu(tester, 'Projekt löschen …');

    expect(find.byKey(const Key('delete-confirm')), findsOneWidget);
    // Zahlen statt Floskel: Wer löscht, soll sehen, wie viel daran hängt.
    expect(find.textContaining('3 Aufnahmen'), findsOneWidget);
    expect(find.textContaining('412 Transkriptsätze'), findsOneWidget);
    expect(find.textContaining('7 Audiodateien'), findsOneWidget);
    expect(find.textContaining('21.0 MB'), findsOneWidget);

    // Die entscheidende Formulierung: nicht „überall", sondern „im Programm".
    expect(find.textContaining('IM PROGRAMM'), findsOneWidget);
    expect(find.textContaining('exportierte Dateien bleiben liegen'),
        findsOneWidget);

    expect(eraser.erased, 0, reason: 'die Abfrage allein löscht nichts');
  });

  testWidgets('Abbrechen löscht nicht', (tester) async {
    final eraser = _FakeEraser();
    await _pump(tester, exporter: _FakeExporter(), eraser: eraser);

    await _openMenu(tester, 'Projekt löschen …');
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(eraser.erased, 0);
    expect(find.byKey(const Key('delete-confirm')), findsNothing);
  });

  testWidgets('Bestätigen löscht und meldet, was entfernt wurde',
      (tester) async {
    final eraser = _FakeEraser();
    await _pump(tester, exporter: _FakeExporter(), eraser: eraser);

    await _openMenu(tester, 'Projekt löschen …');
    await tester.tap(find.byKey(const Key('delete-confirm-yes')));
    await tester.pumpAndSettle();

    expect(eraser.erased, 1);
    expect(find.textContaining('Gelöscht: 3 Aufnahmen'), findsOneWidget);
    expect(find.textContaining('7 Audiodateien'), findsOneWidget);
  });

  testWidgets('bleibt eine Datei liegen, wird das gesagt — nicht „fertig"',
      (tester) async {
    final eraser = _FakeEraser(
      report: const EraseReport(
        recordings: 3,
        sentences: 412,
        summaries: 2,
        audioFilesDeleted: 6,
        audioFilesFailed: ['/tmp/echonote/audio/part_0007.opus'],
      ),
    );
    await _pump(tester, exporter: _FakeExporter(), eraser: eraser);

    await _openMenu(tester, 'Projekt löschen …');
    await tester.tap(find.byKey(const Key('delete-confirm-yes')));
    await tester.pumpAndSettle();

    expect(find.textContaining('ließen sich nicht entfernen'), findsOneWidget,
        reason: 'ein stiller Teilerfolg wäre bei einer Löschfunktion die '
            'gefährlichste Meldung');
    expect(find.textContaining('part_0007.opus'), findsOneWidget);
  });

  // =========================================================================
  // M8: Der Weg zur Aufnahme
  // =========================================================================

  testWidgets('Mikrofon-Knopf führt zur Aufnahmeseite', (tester) async {
    await _pump(tester, exporter: _FakeExporter(), eraser: _FakeEraser());

    await tester.tap(find.byKey(const Key('record-p1')));
    await tester.pumpAndSettle();

    expect(find.byType(RecordingPage), findsOneWidget);
    expect(find.byKey(const Key('start-recording')), findsOneWidget);
    expect(find.textContaining('Mittelalterliche Philosophie'), findsWidgets,
        reason: 'die Aufnahme gehört sichtbar zu einem Projekt');
  });

  testWidgets('ohne Projekt kein Aufnehmen — und ein Weg, eines anzulegen',
      (tester) async {
    // Echte In-Memory-Datenbank: Das Anlegen soll wirklich schreiben, nicht
    // nur einen Fake aufrufen.
    final db = EchoNoteDatabase.memory();
    addTearDown(db.close);
    final tmp = Directory.systemTemp.createTempSync('echonote_prj_');
    addTearDown(() => tmp.deleteSync(recursive: true));

    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      configProvider.overrideWithValue(EchoNoteConfig(
        storageDir: tmp.path,
        whisperBinary: '',
        whisperModel: '',
        vadModel: '',
        llamaBinary: '',
        llmModel: '',
      )),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ProjectsPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Noch keine Projekte'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-project-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('new-project-name')), 'Betriebssysteme');
    await tester.tap(find.byKey(const Key('new-project-create')));
    await tester.pumpAndSettle();

    expect(find.text('Betriebssysteme'), findsOneWidget);
    final stored = (await DriftProjectRepository(db).all()).valueOrNull!;
    expect(stored.single.name, 'Betriebssysteme');
    expect(stored.single.storagePath, tmp.path);
  });
}
