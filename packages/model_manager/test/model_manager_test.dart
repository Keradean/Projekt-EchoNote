import 'package:echonote_domain/echonote_domain.dart';
import 'package:echonote_model_manager/echonote_model_manager.dart';
import 'package:test/test.dart';

final class _FakeSlot implements ModelSlot {
  _FakeSlot(this.kind, {this.loadDelay = Duration.zero});
  @override
  final ModelKind kind;
  final Duration loadDelay;

  bool _loaded = false;
  int loads = 0;
  int unloads = 0;

  /// Protokolliert die Reihenfolge über alle Slots hinweg.
  static final events = <String>[];

  @override
  bool get isLoaded => _loaded;

  @override
  Future<void> load() async {
    await Future<void>.delayed(loadDelay);
    _loaded = true;
    loads++;
    events.add('load:${kind.name}');
  }

  @override
  Future<void> unload() async {
    _loaded = false;
    unloads++;
    events.add('unload:${kind.name}');
  }
}

void main() {
  setUp(_FakeSlot.events.clear);

  test('lädt ein Modell und meldet es als aktiv', () async {
    final whisper = _FakeSlot(ModelKind.whisper);
    final m = SequentialModelManager(slots: {ModelKind.whisper: whisper});

    expect((await m.load(ModelKind.whisper)).isOk, isTrue);
    expect(m.active, ModelKind.whisper);
    expect(whisper.isLoaded, isTrue);
  });

  test('INVARIANTE: ein zweites Modell entlädt zuerst das erste', () async {
    final whisper = _FakeSlot(ModelKind.whisper);
    final llm = _FakeSlot(ModelKind.llm);
    final m = SequentialModelManager(
      slots: {ModelKind.whisper: whisper, ModelKind.llm: llm},
    );

    await m.load(ModelKind.whisper);
    await m.load(ModelKind.llm);

    expect(m.active, ModelKind.llm);
    expect(whisper.isLoaded, isFalse, reason: 'nie koresident');
    expect(llm.isLoaded, isTrue);
    // Die Reihenfolge ist der Beweis: entladen VOR dem nächsten Laden.
    expect(_FakeSlot.events,
        ['load:whisper', 'unload:whisper', 'load:llm']);
  });

  test('erneutes Laden desselben Modells ist ein No-op', () async {
    final whisper = _FakeSlot(ModelKind.whisper);
    final m = SequentialModelManager(slots: {ModelKind.whisper: whisper});

    await m.load(ModelKind.whisper);
    await m.load(ModelKind.whisper);
    expect(whisper.loads, 1);
    expect(whisper.unloads, 0);
  });

  test('parallele Ladeversuche werden serialisiert — nie zwei gleichzeitig',
      () async {
    final whisper =
        _FakeSlot(ModelKind.whisper, loadDelay: const Duration(milliseconds: 40));
    final llm =
        _FakeSlot(ModelKind.llm, loadDelay: const Duration(milliseconds: 40));
    final m = SequentialModelManager(
      slots: {ModelKind.whisper: whisper, ModelKind.llm: llm},
    );

    await Future.wait([m.load(ModelKind.whisper), m.load(ModelKind.llm)]);

    // Kein 'load:llm' vor 'unload:whisper' — die Sperre hält auch bei Nebenläufigkeit.
    final iUnloadWhisper = _FakeSlot.events.indexOf('unload:whisper');
    final iLoadLlm = _FakeSlot.events.indexOf('load:llm');
    expect(iUnloadWhisper, greaterThanOrEqualTo(0));
    expect(iLoadLlm, greaterThan(iUnloadWhisper));
    expect([whisper.isLoaded, llm.isLoaded].where((e) => e).length, 1);
  });

  test('withModel entlädt auch, wenn die Aktion wirft', () async {
    final whisper = _FakeSlot(ModelKind.whisper);
    final m = SequentialModelManager(slots: {ModelKind.whisper: whisper});

    await expectLater(
      m.withModel<void>(ModelKind.whisper, () async => throw StateError('x')),
      throwsStateError,
    );
    expect(whisper.isLoaded, isFalse, reason: 'finally muss entladen');
    expect(m.active, isNull);
  });

  test('withModel liefert Ergebnis und entlädt danach', () async {
    final whisper = _FakeSlot(ModelKind.whisper);
    final m = SequentialModelManager(slots: {ModelKind.whisper: whisper});

    final r = await m.withModel(ModelKind.whisper, () async => 42);
    expect(r.valueOrNull, 42);
    expect(m.active, isNull);
    expect(whisper.unloads, 1);
  });

  test('Speichermessung liest VmRSS/VmHWM des eigenen Prozesses', () {
    final snap = readMemory();
    expect(snap, isNotNull);
    expect(snap!.rssKb, greaterThan(0));
    // VmHWM ist Hochwassermarke → nie kleiner als der aktuelle Verbrauch.
    expect(snap.peakRssKb, greaterThanOrEqualTo(snap.rssKb));
  });
}
