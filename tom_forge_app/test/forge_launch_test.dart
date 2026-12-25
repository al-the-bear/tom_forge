/// The command line of Tom Forge's own app ([ForgeLaunch]): the folder, the
/// files to open, the trails.
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tom_forge_suite/forge_suite.dart';
import 'package:tom_forge_shell/tom_forge_shell.dart'
    show DefaultLayoutController, DefaultShellApi, ForgePreferencesService;

/// [posix] as an absolute path of this host: on Windows `/ws` has no drive,
/// so it is not absolute there (a file named by it is taken relative to the
/// current folder); `C:\ws` is.
String _abs(String posix) =>
    Platform.isWindows ? 'C:${posix.replaceAll('/', r'\')}' : posix;

void main() {
  test(
    'LAUNCH-1: --workspace, files and --trail are read; without a folder the '
    'first file\'s is taken',
    () {
      final a = ForgeLaunch.parse([
        '--workspace=${_abs('/ws')}',
        _abs('/ws/docs/a.pdf'),
        '--trail=pdf, office,other',
        '-v',
      ]);
      expect(a.workspace!.path, _abs('/ws'));
      expect(a.documents, [_abs('/ws/docs/a.pdf')]);
      expect(a.trails, {'pdf', 'office', 'other'});

      final b = ForgeLaunch.parse(['--workspace', _abs('/w2')]);
      expect(b.workspace!.path, _abs('/w2'));
      expect(b.documents, isEmpty);

      final c = ForgeLaunch.parse([_abs('/x/y/report.docx'), _abs('/x/z.pdf')]);
      expect(c.workspace!.path, _abs('/x/y'));
      expect(c.documents, [_abs('/x/y/report.docx'), _abs('/x/z.pdf')]);

      final d = ForgeLaunch.parse(const []);
      expect(d.workspace, isNull);
      expect(d.trails, isEmpty);
      expect(
        ForgeLaunch.parse(['rel.pdf']).documents.single,
        File('rel.pdf').absolute.path,
      );
    },
  );

  test('LAUNCH-2: the files named on the command line open with the user\'s '
      'file-type defaults applied', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'flutter.forge.files.typeDefaults':
          '{"docx":"office.zetaoffice","pdf":"pdf.pdfjs"}',
    });
    final prefs = ForgePreferencesService();
    await prefs.load();
    final shell = DefaultShellApi.withDefaults(
      fileSystemSeed: const {'/docs/notes.txt': 'notes'},
      appName: 'FL-2',
      navigatorKey: GlobalKey<NavigatorState>(),
    );
    addTearDown(shell.dispose);
    final suite = await composeForgeSuite(
      shell: shell,
      workspaceRoot: '/',
      restoreApplications: false,
    );
    final layout = shell.layout as DefaultLayoutController;
    expect(layout.getFileTypeDefaultEditor('docx'), isNull);
    const ForgeLaunch(
      documents: ['/docs/notes.txt'],
    ).openDocuments(suite, preferences: prefs);
    expect(layout.getFileTypeDefaultEditor('docx'), 'office.zetaoffice');
    expect(layout.getFileTypeDefaultEditor('pdf'), 'pdf.pdfjs');
  });
}
