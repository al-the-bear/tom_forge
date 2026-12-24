// Tom Forge's resource files and the `forgeintl` group's packages (the
// workspace guideline i18n.md sections 7 and 8, ui_authorization.md
// section 8; tom_forge forgeintl20).
//
// RA-1: `buildkit :tom-resources --check` assembles the application's texts
// and authorization file from the mounts in buildkit.yaml afresh, runs the
// resource check, and fails when a committed file under assets/resources/
// differs: the assembled files hold every id the composed packages use.
//
// RA-2 … RA-4 hold the group together: every package the group migrated
// has its resource file, its authorization file and both coverage tests (and
// RA-2b the kit's libraries, migrated in the Webwork rework)
// (each package's suite runs them); a package without texts is one
// tom_forge_i18n.md records; no migrated package passes a `ForgeText`
// fallback, and the packages of the Webwork rework that still do are the
// ones tom_forge_i18n.md names (so `ForgeText`'s fallback parameter stays
// until that list is empty). They skip when the two repositories are not
// side by side.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The `forgeintl` group's packages with texts, by repository: each has
/// `lib/resources/<name>_en.json` and `_auth.json`, and
/// `test/i18n_coverage_test.dart` and `test/auth_coverage_test.dart`.
const _migrated = {
  'tom_forge_modules': [
    'tom_forge_shell',
    'tom_forge_suite',
    'tom_forge_single_window_example',
    'tom_forge_terminal',
    'tom_terminal_view',
    'tom_forge_desktop_host',
    'tom_forge_platform_secrets',
    'tom_forge_file_editors',
    'tom_forge_plain_text_editor',
    'tom_forge_yaml_editor',
    'tom_forge_md_editor',
    'tom_forge_dart_editor',
    'tom_forge_quick_open',
    'tom_forge_command_palette',
    'tom_forge_search_view',
    'tom_forge_outline_view',
    'tom_forge_file_explorer',
    'tom_forge_problems_view',
    'tom_forge_output_view',
    'tom_forge_revision_view',
    'tom_forge_quests',
    'tom_forge_quest_view',
    'tom_forge_agentic',
    'tom_website_editor',
    'tom_website_editor_core',
    'tom_forge_pdf_pdfium',
    'tom_forge_pdf_pdfjs',
    'tom_forge_office_lok',
    'tom_forge_office_zetaoffice',
    'tom_md_http',
  ],
};

/// The kit's libraries, migrated in the Webwork rework (webwork
/// 05d_woneb4; tom_forge_i18n.md, "Touched by Webwork"): each has
/// `lib/resources/<name>_en.json` and both coverage tests, and an
/// `_auth.json` where it draws interactive elements (true below). They are
/// widget libraries and a pure-Dart core whose texts are read at the root
/// under their package names (the workspace guideline i18n.md section 4.5).
const _kitLibraries = {
  'tom_forge_core': false,
  'tom_forge_kit': false,
  'tom_forge_shared_ui': true,
  'tom_editors_shared': false,
  'tom_configuration_ui': false,
};

/// The group's packages without texts of their own (tom_forge_i18n.md,
/// "Packages without texts yet"): no resource file, no coverage test.
const _withoutTexts = {
  // The application starts the suite, whose texts are tom_forge_suite's.
  'tom_forge': ['tom_forge_app'],
  'tom_forge_modules': [
    'tom_flow_editor',
    'tom_forge_code_editors',
    'tom_forge_ui',
    'tom_forge_lite_example',
  ],
};

/// The packages of the Webwork rework that still pass a `ForgeText`
/// fallback (tom_forge_i18n.md, "Touched by Webwork").
const _fallbackHolders = {'tom_specs_editor'};

/// `ForgeText('key', 'English')`: the constructor with a fallback
/// (`ForgeText.id` and `ForgeText.literal` are named constructors).
final _fallback = RegExp(r'\bForgeText\(');

/// The two repositories' roots: tom_forge (this package's parent) and
/// tom_forge_modules (cloned at tom_ai/modules_forge beside it).
Map<String, String>? _roots() {
  final forge = p.normalize(p.join(Directory.current.path, '..'));
  final modules = p.normalize(p.join(forge, '..', 'tom_ai', 'modules_forge'));
  if (!Directory(p.join(modules, 'tom_forge_shell')).existsSync()) return null;
  return {'tom_forge': forge, 'tom_forge_modules': modules};
}

/// The lines of [package]'s `lib/` that pass a `ForgeText` fallback, outside
/// comments and `ForgeText`'s own file.
List<String> _fallbackLines(String package) {
  final lib = Directory(p.join(package, 'lib'));
  if (!lib.existsSync()) return const [];
  return [
    for (final file in lib.listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart') &&
          p.basename(file.path) != 'forge_text.dart')
        for (final (i, line) in file.readAsLinesSync().indexed)
          if (!line.trimLeft().startsWith('//') && _fallback.hasMatch(line))
            '${p.relative(file.path, from: package)}:${i + 1}: ${line.trim()}',
  ];
}

void main() {
  test('RA-1: the assembled texts and authorization file are current', () {
    final ProcessResult result;
    try {
      result = Process.runSync('buildkit', [':tom-resources', '--check']);
    } on ProcessException {
      markTestSkipped('buildkit is not on the PATH');
      return;
    }
    expect(
      result.exitCode,
      0,
      reason:
          'buildkit :tom-resources --check\n${result.stdout}\n'
          '${result.stderr}',
    );
  });

  final roots = _roots();
  final skip = roots == null
      ? 'tom_forge_modules is not cloned at tom_ai/modules_forge'
      : null;

  test('RA-2: every migrated package has its resource files and coverage '
      'tests', () {
    final missing = <String>[];
    for (final MapEntry(key: repo, value: packages) in _migrated.entries) {
      for (final name in packages) {
        final dir = p.join(roots![repo]!, name);
        for (final file in [
          'lib/resources/${name}_en.json',
          'lib/resources/${name}_auth.json',
          'test/i18n_coverage_test.dart',
          'test/auth_coverage_test.dart',
        ]) {
          if (!File(p.join(dir, file)).existsSync()) missing.add('$name/$file');
        }
      }
    }
    expect(missing, isEmpty);
  }, skip: skip);

  test("RA-2b: the kit's libraries have their resource files and coverage "
      'tests', () {
    final missing = <String>[];
    final unexpected = <String>[];
    for (final MapEntry(key: name, value: draws) in _kitLibraries.entries) {
      final dir = p.join(roots!['tom_forge_modules']!, name);
      for (final file in [
        'lib/resources/${name}_en.json',
        'test/i18n_coverage_test.dart',
        'test/auth_coverage_test.dart',
        if (draws) 'lib/resources/${name}_auth.json',
      ]) {
        if (!File(p.join(dir, file)).existsSync()) missing.add('$name/$file');
      }
      if (!draws &&
          File(p.join(dir, 'lib/resources/${name}_auth.json')).existsSync()) {
        unexpected.add('$name: it declares elements now; mark it true');
      }
    }
    expect(missing, isEmpty);
    expect(unexpected, isEmpty);
  }, skip: skip);

  test('RA-3: a package without texts has no resource file', () {
    final found = <String>[];
    for (final MapEntry(key: repo, value: packages) in _withoutTexts.entries) {
      for (final name in packages) {
        final dir = p.join(roots![repo]!, name);
        expect(Directory(dir).existsSync(), isTrue, reason: name);
        if (File(p.join(dir, 'lib/resources/${name}_en.json')).existsSync()) {
          found.add('$name: move it to _migrated, with its coverage tests');
        }
      }
    }
    expect(found, isEmpty);
  }, skip: skip);

  test('RA-4: only the Webwork rework\'s packages still pass a ForgeText '
      'fallback', () {
    final passing = <String>[];
    for (final MapEntry(key: repo, value: packages) in _migrated.entries) {
      for (final name in packages) {
        passing.addAll(_fallbackLines(p.join(roots![repo]!, name)));
      }
    }
    for (final name in _kitLibraries.keys) {
      passing.addAll(
        _fallbackLines(p.join(roots!['tom_forge_modules']!, name)),
      );
    }
    expect(
      passing,
      isEmpty,
      reason: 'a migrated package names its texts by id',
    );
    final holders = {
      for (final name in _fallbackHolders)
        if (_fallbackLines(
          p.join(roots!['tom_forge_modules']!, name),
        ).isNotEmpty)
          name,
    };
    expect(
      holders,
      _fallbackHolders,
      reason:
          'a package that no longer passes one leaves _fallbackHolders '
          'and tom_forge_i18n.md; with none left, ForgeText loses its '
          'fallback parameter (forgeintl20)',
    );
  }, skip: skip);
}
