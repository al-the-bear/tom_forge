/// The analyzer summaries this app ships are readable by the analyzer it
/// runs on: every summary of `tom_forge_suite` (the pair every app on Forge ships) carries the stamp of the
/// Dart SDK and the analyzer data version the app resolves
/// (`currentToolchainKey`; a test links the app's own analyzer). A lock
/// upgrade that moves `analyzer` fails here until the summaries are rebuilt
/// with `tom_dart_editor_bundler`
/// (`tom_dart_analysis/doc/package_summary_generation.md`): with summaries of
/// another analyzer a code field would be plain text without an error.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tom_analyzer_shared/tom_analyzer_shared.dart'
    show SummaryStamp, currentToolchainKey, readPackageRoots;

void main() {
  test('SUMSTAMP-1: every shipped summary is stamped with the toolchain the '
      'app runs', () {
    final suite = readPackageRoots(
      File('.dart_tool/package_config.json'),
    )['tom_forge_suite'];
    expect(suite, isNotNull, reason: 'tom_forge_suite is not resolved');
    final dir = Directory('$suite/assets/summaries');
    final summaries = dir.existsSync()
        ? dir
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.sum'))
              .toList()
        : <File>[];
    expect(summaries, isNotEmpty, reason: '${dir.path}: no summaries');
    for (final summary in summaries) {
      expect(
        SummaryStamp.readFor(summary.path)?.toolchain,
        currentToolchainKey(),
        reason: '${summary.path}: rebuild it with tom_dart_editor_bundler',
      );
    }
  });
}
