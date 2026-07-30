/// Ausführung von llama.cpp mit erzwungener Ausgabestruktur (M6b).
library;

import 'dart:io';

/// Führt das LLM mit einer **GBNF-Grammatik** aus.
///
/// Die Grammatik ist der Unterschied zwischen Bitte und Garantie: Ohne sie wäre
/// „jede Aussage trägt eine Quelle" reine Prompt-Hoffnung, mit ihr ist eine
/// Ausgabe ohne Quellenangabe syntaktisch unmöglich.
abstract interface class LlamaRunner {
  Future<String> run({
    required String prompt,
    required String grammar,
    int maxTokens,
  });
}

final class LlamaOptions {
  const LlamaOptions({
    required this.binaryPath,
    required this.modelPath,
    this.threads = 8,
    this.contextSize = 4096,
  });

  final String binaryPath;
  final String modelPath;
  final int threads;
  final int contextSize;
}

/// Produktiver Runner: `llama-cli` als Subprozess, CPU-only.
final class LlamaCliRunner implements LlamaRunner {
  const LlamaCliRunner(this.options);

  final LlamaOptions options;

  @override
  Future<String> run({
    required String prompt,
    required String grammar,
    int maxTokens = 900,
  }) async {
    final dir = await Directory.systemTemp.createTemp('echonote_llm_');
    try {
      final promptFile = File('${dir.path}/prompt.txt');
      final grammarFile = File('${dir.path}/grammar.gbnf');
      await promptFile.writeAsString(prompt);
      await grammarFile.writeAsString(grammar);

      final r = await Process.run(
        options.binaryPath,
        [
          '-m', options.modelPath,
          '-ngl', '0', // CPU-only (FLOOR)
          '-t', '${options.threads}',
          '-c', '${options.contextSize}',
          '-n', '$maxTokens',
          '--temp', '0', // deterministisch, keine kreative Ergänzung
          '--jinja', '-st', '--no-display-prompt',
          '--grammar-file', grammarFile.path,
          '-f', promptFile.path,
        ],
        // Die Ausgabe kann durch abgeschnittene Mehrbyte-Zeichen im Prompt-Echo
        // ungültiges UTF-8 enthalten; tolerant dekodieren statt zu scheitern.
        stdoutEncoding: const SystemEncoding(),
      );
      if (r.exitCode != 0) {
        throw ProcessException(
            options.binaryPath, const [], '${r.stderr}', r.exitCode);
      }
      return '${r.stdout}';
    } finally {
      await dir.delete(recursive: true).catchError((_) => dir);
    }
  }
}
