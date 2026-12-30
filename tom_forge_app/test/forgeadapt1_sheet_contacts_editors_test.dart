// Copyright (c) 2026 Peter Nicolai Alexis Kyaw
// SPDX-License-Identifier: BSD-3-Clause

/// forgeadapt1 — Tom Forge opens a `.csv` file in the sheet editor and a
/// `.vcf` file in the contacts editor (the editor types the suite composes,
/// `tom_forge_sheet_editor` and `tom_forge_contacts_editor`):
///
/// - FA1-1: a CSV file opens in the sheet editor; an edit is saved into the
///   file, and the file opened again shows it;
/// - FA1-2: a vCard file opens in the contacts editor; a contact edited is
///   saved into the file, and the file opened again shows it;
/// - FA1-3: the editor picker offers each by content type.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tom_contacts_model/tom_contacts_model.dart';
import 'package:tom_forge_contacts_editor/tom_forge_contacts_editor.dart';
import 'package:tom_forge_kit/tom_forge_kit.dart';
import 'package:tom_forge_sheet_editor/tom_forge_sheet_editor.dart';
import 'package:tom_forge_shell/tom_forge_shell.dart' show DefaultShellApi;
import 'package:tom_forge_suite/forge_suite.dart';
import 'package:tom_formula/tom_formula.dart' show CellAddress;
import 'package:tom_sheet/tom_sheet.dart';
import 'package:tom_sheet_ui/tom_sheet_ui.dart';

const _files = {
  '/ws/stock.csv': 'Item,Qty,Price\r\nApples,3,0.5\r\nPears,2,=B3*0.4\r\n',
  '/ws/people.vcf':
      'BEGIN:VCARD\r\nVERSION:4.0\r\nUID:urn:uuid:ada\r\n'
      'FN:Ada Lovelace\r\nEMAIL:ada@example.org\r\nEND:VCARD\r\n',
};

final _stock = Uri.file('/ws/stock.csv');
final _people = Uri.file('/ws/people.vcf');

Future<ForgeSuite> _mount(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1600, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final navigatorKey = GlobalKey<NavigatorState>();
  final shell = DefaultShellApi.withDefaults(
    fileSystemSeed: _files,
    appName: 'sheet and contacts editors',
    navigatorKey: navigatorKey,
  );
  // The scaffold disposes the shell when the app unmounts.
  final suite = (await tester.runAsync(
    () => composeForgeSuite(
      shell: shell,
      workspaceRoot: '/ws',
      navigatorKey: navigatorKey,
      restoreApplications: false,
    ),
  ))!;
  await tester.pumpWidget(
    ForgeApp(
      shell: shell,
      navigatorKey: navigatorKey,
      onWorkspaceSelected: (_) {},
      workspaceReady: true,
    ),
  );
  await tester.pumpAndSettle();
  return suite;
}

/// Pumps until [done] holds (the shell reads and writes files
/// asynchronously).
Future<void> _until(
  WidgetTester tester,
  bool Function() done,
  String what,
) async {
  for (var i = 0; i < 250; i++) {
    if (done()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  fail('$what never happened');
}

/// Opens [uri] as Open does and waits until its editor is the active one.
Future<ForgeEditor> _open(
  WidgetTester tester,
  ForgeSuite suite,
  Uri uri,
) async {
  suite.shell.layout.openFile(uri);
  await _until(
    tester,
    () => suite.shell.systemState.activeEditor?.uri == uri,
    'opening ${uri.path}',
  );
  await tester.pumpAndSettle();
  return suite.shell.systemState.activeEditor!;
}

Future<void> _save(
  WidgetTester tester,
  ForgeSuite suite,
  ForgeEditor editor,
) async {
  expect(suite.shell.executeAction('file.save'), isTrue);
  await _until(tester, () => !editor.isDirty.value, 'the save');
}

/// Closes [editor] and opens its file again.
Future<ForgeEditor> _reopen(
  WidgetTester tester,
  ForgeSuite suite,
  ForgeEditor editor,
) async {
  final uri = editor.uri;
  await suite.shell.editorHost.closeEditor(editor);
  await tester.pumpAndSettle();
  final again = await _open(tester, suite, uri);
  expect(again, isNot(same(editor)));
  return again;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('FA1-1: a CSV file opens in the sheet editor; an edit is saved '
      'and seen when the file is opened again', (tester) async {
    final suite = await _mount(tester);
    final editor = await _open(tester, suite, _stock);
    expect(editor, isA<ForgeSheetEditor>());
    expect(forgeEditorTypeIdOf(editor), forgeSheetEditorTypeId);
    final grid = tester.widget<TomSheetGrid>(
      find.byKey(const Key('forge-sheet-grid')),
    );

    final b2 = CellAddress.parse('B2');
    await grid.editor!.paste(SheetClip.fromText('5', at: b2), b2);
    await tester.pumpAndSettle();
    expect(editor.isDirty.value, isTrue);
    await _save(tester, suite, editor);
    expect(
      await suite.shell.fileSystem.readText(_stock),
      'Item,Qty,Price\r\nApples,5,0.5\r\nPears,2,=B3*0.4\r\n',
    );

    final again = await _reopen(tester, suite, editor);
    expect((again as ForgeSheetEditor).sheet.cells[b2]!.value, 5);
    expect(again.isDirty.value, isFalse);
  });

  testWidgets('FA1-2: a vCard file opens in the contacts editor; a contact '
      'edited is saved and seen when the file is opened again', (tester) async {
    final suite = await _mount(tester);
    final editor = await _open(tester, suite, _people);
    expect(editor, isA<ForgeContactsEditor>());
    expect(forgeEditorTypeIdOf(editor), forgeContactsEditorTypeId);
    final contacts = editor as ForgeContactsEditor;
    final ada = contacts.contacts.single;

    contacts.edit(ada);
    contacts.finishEditing(ada.copyWith(fn: const ContactValue('Ada King')));
    await tester.pumpAndSettle();
    expect(contacts.isDirty.value, isTrue);
    await _save(tester, suite, contacts);
    expect(
      await suite.shell.fileSystem.readText(_people),
      contains('FN:Ada King'),
    );

    final again = await _reopen(tester, suite, contacts);
    final reopened = (again as ForgeContactsEditor).contacts.single;
    expect(reopened.displayName, 'Ada King');
    expect(reopened.email.single.value, 'ada@example.org');
  });

  testWidgets('FA1-3: the picker offers the sheet editor for text/csv and '
      'the contacts editor for text/vcard', (tester) async {
    final suite = await _mount(tester);
    final picker = suite.shell.editorPicker;

    final csv = await picker.choicesFor(
      ForgeContentItem(Uri.parse('memory:/export'), contentType: 'text/csv'),
    );
    expect(csv.choices.map((c) => c.id), contains(forgeSheetEditorTypeId));
    final vcard = await picker.choicesFor(
      ForgeContentItem(Uri.parse('memory:/card'), contentType: 'text/vcard'),
    );
    expect(vcard.choices.map((c) => c.id), contains(forgeContactsEditorTypeId));
  });
}
