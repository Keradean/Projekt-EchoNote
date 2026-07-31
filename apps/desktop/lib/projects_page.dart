/// Projektübersicht mit Export und sicherem Löschen (M7).
///
/// Löst zugleich das v1-Provisorium auf, das bisher direkt auf eine feste
/// Aufnahme-ID sprang: Ein Projekt löschen kann man nicht aus dem Transkript
/// heraus.
library;

import 'package:echonote_domain/echonote_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'di.dart';
import 'recording_page.dart';
import 'transcript_page.dart';
import 'transcription_run.dart';
import 'transcription_run_view.dart';

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  @override
  void initState() {
    super.initState();
    // Beim Start nachsehen, ob eine abgestürzte Aufnahme liegengeblieben ist —
    // und das Ergebnis **sagen**. Eine stille Wiederherstellung wäre kaum
    // besser als keine: Der Nutzer wüsste nicht, dass sein Material gerettet
    // wurde, und ob es vollständig ist.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final count =
          await ref.read(recoverPendingRecordingsProvider.future).catchError(
                (Object _) => 0,
              );
      if (!mounted || count == 0) return;
      ref.invalidate(projectsProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$count ${count == 1 ? 'Segment' : 'Segmente'} einer '
            'abgebrochenen Aufnahme wiederhergestellt.'),
        duration: const Duration(seconds: 8),
      ));
    });
  }

  Future<void> _createProject() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('new-project'),
        title: const Text('Neues Projekt'),
        content: TextField(
          key: const Key('new-project-name'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'z. B. Betriebssysteme',
          ),
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            key: const Key('new-project-create'),
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Anlegen'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;

    final now = DateTime.now();
    await ref.read(projectRepositoryProvider).create(Project(
          id: ProjectId('prj-${now.microsecondsSinceEpoch}'),
          name: name.trim(),
          createdAt: now,
          storagePath: ref.read(configProvider).storageDir,
        ));
    ref.invalidate(projectsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('EchoNote'),
        // Auch hier, nicht nur im Transkript: Wer den Lauf startet und
        // zurückgeht, muss sehen, dass er weiterläuft.
        actions: const [TranscriptionRunIndicator()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-project-button'),
        onPressed: _createProject,
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Neues Projekt'),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Fehler: $e')),
        data: (list) => list.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Noch keine Projekte vorhanden — leg eines an, '
                      'dann kannst du aufnehmen.'),
                ),
              )
            : ListView(
                children: [for (final p in list) _ProjectTile(project: p)],
              ),
      ),
    );
  }
}

class _ProjectTile extends ConsumerWidget {
  const _ProjectTile({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordings = ref.watch(recordingsProvider(project.id));

    return ExpansionTile(
      key: Key('project-${project.id.value}'),
      leading: const Icon(Icons.folder_outlined),
      title: Text(project.name),
      subtitle: Text(recordings.when(
        loading: () => 'lädt …',
        error: (_, __) => 'Aufnahmen nicht lesbar',
        data: (r) => '${r.length} ${r.length == 1 ? 'Aufnahme' : 'Aufnahmen'}',
      )),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Aufnehmen ist die Hauptsache des Programms — sie gehört nicht ins
          // Menü, sondern sichtbar an das Projekt.
          IconButton(
            key: Key('record-${project.id.value}'),
            tooltip: 'Aufnahme starten',
            icon: const Icon(Icons.mic),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => RecordingPage(project: project),
            )),
          ),
          _ProjectMenu(project: project),
        ],
      ),
      children: [
        ...recordings.when(
          loading: () => const [LinearProgressIndicator()],
          error: (e, _) => [ListTile(title: Text('Fehler: $e'))],
          data: (list) => [
            for (final r in list)
              ListTile(
                key: Key('recording-${r.id.value}'),
                leading: const Icon(Icons.graphic_eq),
                title: Text(r.title),
                trailing: _RecordingMenu(recording: r),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => TranscriptPage(recordingId: r.id),
                )),
              ),
          ],
        ),
      ],
    );
  }
}

/// Verwaltung **einer** Aufnahme.
///
/// Trägt Umbenennen und Löschen; Verschieben kommt in dasselbe Menü. Die
/// Aktionen sind bewusst hier und nicht auf der Transkriptseite: Man verwaltet
/// Aufnahmen in der Liste, in der man sie sieht.
class _RecordingMenu extends ConsumerWidget {
  const _RecordingMenu({required this.recording});
  final Recording recording;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        key: Key('recording-menu-${recording.id.value}'),
        tooltip: 'Aufnahme verwalten',
        onSelected: (value) => switch (value) {
          'rename' => _rename(context, ref),
          _ => _confirmDelete(context, ref),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'rename',
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Umbenennen …'),
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('Aufnahme löschen …'),
            ),
          ),
        ],
      );

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: recording.title);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('rename-recording'),
        title: const Text('Aufnahme umbenennen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('rename-recording-name'),
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'z. B. Vorlesung 3 — Halbleiter',
              ),
              onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
            ),
            const SizedBox(height: 12),
            // Der Satz nimmt eine naheliegende Sorge vorweg: Wer schon einmal
            // Dateien über den Namen verloren hat, benennt sonst lieber nicht um.
            Text(
              'Der Name ist nur die Beschriftung. Aufnahmedateien, Transkript, '
              'Suche und der Sprung zur Originalstelle bleiben unberührt.',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            key: const Key('rename-recording-save'),
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Umbenennen'),
          ),
        ],
      ),
    );
    // Abbrechen liefert `null`, ein geleertes Feld den leeren String — das ist
    // nicht dasselbe: Ersteres ändert nichts, Letzteres setzt auf den
    // Vorgabenamen zurück.
    if (name == null) return;

    final messenger = ScaffoldMessenger.of(context);
    final result = await ref.read(renameRecordingProvider)(recording, name);
    ref.invalidate(recordingsProvider(recording.projectId));

    messenger.showSnackBar(SnackBar(
      content: Text(result.fold(
        (r) => name.trim().isEmpty
            ? 'Leerer Name — die Aufnahme heißt wieder „${r.title}".'
            : 'Umbenannt in „${r.title}".',
        (e) => 'Umbenennen fehlgeschlagen: ${e.userMessage}',
      )),
    ));
  }

  /// Fragt **mit Zahlen** nach und verspricht nur, was eingelöst wird.
  ///
  /// Wie beim Projekt-Löschen (M7) — eine Ebene tiefer und mit einem Zusatz,
  /// den es dort nicht gibt: Läuft gerade eine Transkription, wird das gesagt.
  /// Der Lauf nimmt keinen Schaden (die Fremdschlüssel verhindern, dass
  /// gelöschte Segmente wieder auftauchen), aber ein „Fehler"-Eintrag in der
  /// Laufbilanz wäre sonst rätselhaft.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final eraser = ref.read(recordingEraserProvider);
    final running = ref.read(transcriptionRunProvider) is TranscriptionRunning;

    final previewResult = await eraser.preview(recording.id);
    if (!context.mounted) return;
    final preview = previewResult.valueOrNull;
    if (preview == null) {
      messenger.showSnackBar(SnackBar(
        content: Text(previewResult.fold(
          (_) => 'Unbekannter Fehler',
          (e) => e.userMessage,
        )),
      ));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('delete-recording-confirm'),
        title: Text('„${preview.title}" löschen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Entfernt wird: ${preview.segments} '
                '${preview.segments == 1 ? 'Segment' : 'Segmente'}, '
                '${preview.sentences} Transkriptsätze'
                '${preview.hasSummary ? ', die Zusammenfassung samt Belegen' : ''} '
                'und ${preview.audioFiles} '
                '${preview.audioFiles == 1 ? 'Audiodatei' : 'Audiodateien'} '
                '(${_mb(preview.audioBytes)}).'),
            const SizedBox(height: 12),
            const Text(
              'Damit ist diese Aufnahme IM PROGRAMM gelöscht: Datenbank, '
              'Suchindizes und die Audiodateien. Andere Aufnahmen des Projekts '
              'bleiben unberührt. Bereits exportierte Dateien bleiben liegen — '
              'die gehören dir und weiß EchoNote nicht mehr zu finden.',
            ),
            if (running) ...[
              const SizedBox(height: 12),
              Text(
                'Gerade läuft eine Transkription. Sie läuft weiter; steckt '
                'diese Aufnahme darin, zählt sie am Ende als Fehler — das ist '
                'dann kein Defekt, sondern die gelöschte Aufnahme.',
                key: const Key('delete-recording-running-hint'),
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            const Text('Das lässt sich nicht rückgängig machen.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            key: const Key('delete-recording-confirm-yes'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Endgültig löschen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final report = await eraser.erase(recording.id);
    ref.invalidate(recordingsProvider(recording.projectId));

    messenger.showSnackBar(SnackBar(
      content: Text(report.fold(
        (r) => r.complete
            ? 'Gelöscht: ${r.segments} Segmente, ${r.sentences} Sätze, '
                '${r.audioFilesDeleted} Audiodateien.'
            : 'Datenbank gelöscht, aber ${r.audioFilesFailed.length} '
                'Datei(en) ließen sich nicht entfernen: '
                '${r.audioFilesFailed.first} …',
        (e) => 'Löschen fehlgeschlagen: ${e.userMessage}',
      )),
      duration: const Duration(seconds: 8),
    ));
  }
}

class _ProjectMenu extends ConsumerWidget {
  const _ProjectMenu({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
        key: Key('project-menu-${project.id.value}'),
        onSelected: (value) => switch (value) {
          'md' => _export(context, ref, markdown: true),
          'json' => _export(context, ref, markdown: false),
          _ => _confirmDelete(context, ref),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'md',
            child: ListTile(
              leading: Icon(Icons.description_outlined),
              title: Text('Als Markdown exportieren'),
            ),
          ),
          PopupMenuItem(
            value: 'json',
            child: ListTile(
              leading: Icon(Icons.data_object),
              title: Text('Als JSON exportieren'),
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('Projekt löschen …'),
            ),
          ),
        ]);
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref, {
    required bool markdown,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final exporter = ref.read(exporterProvider);
    final result = markdown
        ? await exporter.exportMarkdown(project.id)
        : await exporter.exportJson(project.id);

    messenger.showSnackBar(SnackBar(
      content: Text(result.fold(
        (path) => 'Exportiert nach $path',
        (e) => 'Export fehlgeschlagen: ${e.userMessage}',
      )),
      duration: const Duration(seconds: 8),
    ));
  }

  /// Fragt **mit Zahlen** nach und verspricht nur, was eingelöst wird.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final eraser = ref.read(projectEraserProvider);

    final previewResult = await eraser.preview(project.id);
    if (!context.mounted) return;
    final preview = previewResult.valueOrNull;
    if (preview == null) {
      messenger.showSnackBar(SnackBar(
        content: Text(previewResult.fold(
          (_) => 'Unbekannter Fehler',
          (e) => e.userMessage,
        )),
      ));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('delete-confirm'),
        title: Text('„${preview.projectName}" löschen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Entfernt wird: ${preview.recordings} '
                '${preview.recordings == 1 ? 'Aufnahme' : 'Aufnahmen'}, '
                '${preview.sentences} Transkriptsätze, '
                '${preview.summaries} '
                '${preview.summaries == 1 ? 'Zusammenfassung' : 'Zusammenfassungen'} '
                'und ${preview.audioFiles} Audiodateien '
                '(${_mb(preview.audioBytes)}).'),
            const SizedBox(height: 12),
            // Der Satz ist bewusst so genau: „überall gelöscht" könnte niemand
            // einlösen — exportierte Dateien liegen längst woanders.
            const Text(
              'Damit ist alles davon IM PROGRAMM gelöscht: Datenbank, '
              'Suchindizes und die Audiodateien. Bereits exportierte Dateien '
              'bleiben liegen — die gehören dir und weiß EchoNote nicht mehr '
              'zu finden.',
            ),
            const SizedBox(height: 12),
            const Text('Das lässt sich nicht rückgängig machen.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            key: const Key('delete-confirm-yes'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Endgültig löschen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final report = await eraser.erase(project.id);
    ref.invalidate(projectsProvider);
    messenger.showSnackBar(SnackBar(
      content: Text(report.fold(
        (r) => r.complete
            ? 'Gelöscht: ${r.recordings} Aufnahmen, ${r.sentences} Sätze, '
                '${r.audioFilesDeleted} Audiodateien.'
            : 'Datenbank gelöscht, aber ${r.audioFilesFailed.length} '
                'Audiodatei(en) ließen sich nicht entfernen: '
                '${r.audioFilesFailed.first} …',
        (e) => 'Löschen fehlgeschlagen: ${e.userMessage}',
      )),
      duration: const Duration(seconds: 8),
    ));
  }
}

String _mb(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).round()} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
