// Copyright (c) 2026 Peter Nicolai Alexis Kyaw
// SPDX-License-Identifier: BSD-3-Clause

/// forgeadapt2 — Tom Forge opens single-section Webwork documents in the
/// sheet, contacts and board kinds (`ForgeSuiteModule.sectionDocuments`):
///
/// - FA2-1..3: a sheet, a contacts and a board document, each as a
///   `.webwork` folder, a `.webwork.zip` and a `.webwork.kdbx` file, opens
///   in its kind, is edited, saved into the same container, and shows the
///   edit when opened again;
/// - FA2-4: the editor picker offers each kind by the section's body type.
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tom_board/tom_board.dart';
import 'package:tom_contacts_model/tom_contacts_model.dart';
import 'package:tom_document_format/kdbx.dart';
import 'package:tom_document_format/tom_document_format.dart';
import 'package:tom_file_system/tom_file_system.dart';
import 'package:tom_forge_board_editor/tom_forge_board_editor.dart';
import 'package:tom_forge_contacts_editor/tom_forge_contacts_editor.dart';
import 'package:tom_forge_kit/tom_forge_kit.dart';
import 'package:tom_forge_sheet_editor/tom_forge_sheet_editor.dart';
import 'package:tom_forge_shell/tom_forge_shell.dart'
    show DefaultNotificationManager, DefaultShellApi;
import 'package:tom_forge_suite/forge_suite.dart';
import 'package:tom_formula/tom_formula.dart' show CellAddress;
import 'package:tom_kdbx_store/tom_kdbx_store.dart';
import 'package:tom_sheet/tom_sheet.dart';
import 'package:tom_sheet_ui/tom_sheet_ui.dart';
import 'package:tom_todo_model/tom_todo_model.dart';

final _now = DateTime.utc(2026, 12, 30, 10);
Credentials _key() => Credentials(ProtectedValue.fromString('forge-key'));

TomSingleSectionDocument _sheetDocument() => TomSingleSectionDocument.create(
  rootId: 'root-sheet',
  sectionId: 'sheet-1',
  title: 'Stock',
  bodyType: TomDocumentBodyTypes.spreadsheet,
  body: {
    'columns': [
      {'key': 'A'},
      {'key': 'B'},
    ],
    'cells': {
      'A1': {'value': 'Item'},
      'B1': {'value': 5},
    },
  },
  now: _now,
);

TomSingleSectionDocument _contactsDocument() => TomSingleSectionDocument.create(
  rootId: 'root-contacts',
  sectionId: 'contacts-1',
  title: 'People',
  bodyType: TomDocumentBodyTypes.contacts,
  body: const ContactsSectionCodec().encode([
    const Contact(uid: 'urn:uuid:ada', fn: ContactValue('Ada Lovelace')),
  ]),
  now: _now,
);

TomSingleSectionDocument _boardDocument() => TomSingleSectionDocument.create(
  rootId: 'root-board',
  sectionId: 'board-1',
  title: 'Work',
  bodyType: TomDocumentBodyTypes.kanban,
  body: {
    'columns': [
      {
        'name': 'Open',
        'match': {'status': 'not-started'},
      },
      {
        'name': 'Done',
        'match': {'status': 'completed'},
      },
    ],
  },
  children: [
    {
      'id': 'task-1',
      'title': 'Write the report',
      'created': '2026-12-30T10:00:00Z',
      'updated': '2026-12-30T10:00:00Z',
    },
  ],
  now: _now,
);

/// Writes [document] at [uri] in its form.
Future<void> _store(
  TomFileSystem files,
  Uri uri,
  TomSingleSectionDocument document,
) async {
  const bundle = TomBundleDocumentFormat();
  switch (TomDocumentForm.of(uri)!) {
    case TomDocumentForm.folder:
      await files.create(uri, directory: true);
      await bundle.write(
        TomFileSystemBundleMedium(files, uri),
        document.parts,
        now: _now,
      );
    case TomDocumentForm.zip:
      await files.write(
        uri,
        await bundle.writeZip(null, document.parts, now: _now),
      );
    case TomDocumentForm.kdbx:
      final file = const TomKdbxDocumentFormat().create(document.parts, _key());
      await files.write(uri, Uint8List.fromList(await file.save()));
  }
}

/// The single-section document stored at [uri].
Future<TomSingleSectionDocument> _read(TomFileSystem files, Uri uri) async {
  final parts = TomDocumentForm.of(uri) == TomDocumentForm.kdbx
      ? (await TomKdbxDocumentFiles().read(files, uri, _key())).parts
      : (await const TomDocumentFiles().read(files, uri)).parts;
  return TomSingleSectionDocument.of(parts)!;
}

/// Tom Forge composed over a shell holding [document] at [uri].
Future<ForgeSuite> _mount(
  WidgetTester tester,
  Uri uri,
  TomSingleSectionDocument document,
) async {
  await tester.binding.setSurfaceSize(const Size(1600, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final navigatorKey = GlobalKey<NavigatorState>();
  final shell = DefaultShellApi.withDefaults(
    fileSystemSeed: const {'/ws/README.md': '# Workspace\n'},
    appName: 'single-section documents',
    navigatorKey: navigatorKey,
  );
  await tester.runAsync(() => _store(shell.fileSystem, uri, document));
  final suite = (await tester.runAsync(
    () => composeForgeSuite(
      shell: shell,
      workspaceRoot: '/ws',
      navigatorKey: navigatorKey,
      restoreApplications: false,
      sectionDocumentKey: (_) async => _key(),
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

Future<void> _until(
  WidgetTester tester,
  bool Function() done,
  String what,
) async {
  for (var i = 0; i < 300; i++) {
    if (done()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  fail('$what never happened');
}

/// Opens [uri] through the host, as Open does, and answers its editor.
Future<ForgeEditor> _open(
  WidgetTester tester,
  ForgeSuite suite,
  Uri uri,
) async {
  final notices = suite.shell.notifications as DefaultNotificationManager;
  final before = notices.history.value.length;
  await tester.runAsync(() => suite.shell.openFile(uri));
  await _until(
    tester,
    () =>
        suite.shell.systemState.activeEditor?.uri == uri ||
        notices.history.value.length > before,
    'opening $uri',
  );
  expect(
    notices.history.value.skip(before).map((n) => n.message),
    isEmpty,
    reason: 'opening $uri',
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

/// Closes [editor] and opens its document again.
Future<ForgeEditor> _reopen(
  WidgetTester tester,
  ForgeSuite suite,
  ForgeEditor editor,
) async {
  await suite.shell.editorHost.closeEditor(editor);
  await tester.pumpAndSettle();
  final again = await _open(tester, suite, editor.uri);
  expect(again, isNot(same(editor)));
  return again;
}

const _forms = ['webwork', 'webwork.zip', 'webwork.kdbx'];

Uri _uri(String name, String form) => form == 'webwork'
    ? Uri.directory('/ws/$name.$form')
    : Uri.file('/ws/$name.$form');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('FA2-1: a sheet document in each form opens in the sheet kind, '
      'is edited, saved and seen again', (tester) async {
    for (final form in _forms) {
      final uri = _uri('stock', form);
      final suite = await _mount(tester, uri, _sheetDocument());
      final editor = await _open(tester, suite, uri);
      expect(editor, isA<ForgeSheetEditor>(), reason: form);
      expect((editor as ForgeSheetEditor).isSectionDocument, isTrue);

      final grid = tester.widget<TomSheetGrid>(
        find.byKey(const Key('forge-sheet-grid')),
      );
      final b1 = CellAddress.parse('B1');
      await grid.editor!.paste(SheetClip.fromText('7', at: b1), b1);
      await tester.pumpAndSettle();
      expect(editor.isDirty.value, isTrue, reason: form);
      await _save(tester, suite, editor);
      final stored = (await tester.runAsync(
        () => _read(suite.shell.fileSystem, uri),
      ))!;
      expect(((stored.body! as Map)['cells'] as Map)['B1'], {
        'value': 7,
      }, reason: form);

      final again = await _reopen(tester, suite, editor) as ForgeSheetEditor;
      expect(again.sheet.cells[b1]!.value, 7, reason: form);
      expect(again.isDirty.value, isFalse);
    }
  });

  testWidgets('FA2-2: a contacts document in each form opens in the contacts '
      'kind, is edited, saved and seen again', (tester) async {
    for (final form in _forms) {
      final uri = _uri('people', form);
      final suite = await _mount(tester, uri, _contactsDocument());
      final editor = await _open(tester, suite, uri);
      expect(editor, isA<ForgeContactsEditor>(), reason: form);
      final contacts = editor as ForgeContactsEditor;
      final ada = contacts.contacts.single;
      contacts.edit(ada);
      contacts.finishEditing(ada.copyWith(fn: const ContactValue('Ada King')));
      await tester.pumpAndSettle();
      await _save(tester, suite, contacts);
      final stored = (await tester.runAsync(
        () => _read(suite.shell.fileSystem, uri),
      ))!;
      expect(
        const ContactsSectionCodec()
            .decode(stored.body! as Map)
            .single
            .displayName,
        'Ada King',
        reason: form,
      );

      final again =
          await _reopen(tester, suite, contacts) as ForgeContactsEditor;
      expect(again.contacts.single.displayName, 'Ada King', reason: form);
    }
  });

  testWidgets('FA2-3: a board document in each form opens in the board kind; '
      'a card dropped into Done is completed, saved and seen again', (
    tester,
  ) async {
    for (final form in _forms) {
      final uri = _uri('work', form);
      final suite = await _mount(tester, uri, _boardDocument());
      final editor = await _open(tester, suite, uri);
      expect(editor, isA<ForgeBoardEditor>(), reason: form);
      final board = editor as ForgeBoardEditor;
      final card = board.projection.columns.first.cards.single;
      final plan = BoardDrop.plan(
        column: board.projection.board.columns[1],
        item: card.item!,
        record: card.record!,
        today: _now,
      );
      expect(plan.accepted, isTrue);
      board.applyDrop(card, plan);
      await tester.pumpAndSettle();
      await _save(tester, suite, board);
      final stored = (await tester.runAsync(
        () => _read(suite.shell.fileSystem, uri),
      ))!;
      expect((stored.children.single as Map)['status'], 'completed');

      final again = await _reopen(tester, suite, board) as ForgeBoardEditor;
      expect(again.items.single.status, TomTodoStatus.completed);
      expect(again.projection.columns[1].cards, hasLength(1));
    }
  });

  testWidgets('FA2-4: the picker offers each kind by the section\'s body '
      'type', (tester) async {
    final uri = _uri('stock', 'webwork.zip');
    final suite = await _mount(tester, uri, _sheetDocument());
    final picker = suite.shell.editorPicker;
    for (final (type, id) in [
      (TomDocumentBodyTypes.spreadsheet, forgeSheetSectionKindId),
      (TomDocumentBodyTypes.contacts, forgeContactsSectionKindId),
      (TomDocumentBodyTypes.kanban, forgeBoardSectionKindId),
    ]) {
      final answer = (await tester.runAsync(
        () => picker.choicesFor(ForgeContentItem(uri, contentType: type)),
      ))!;
      expect(answer.choices.map((c) => c.id), contains(id), reason: type);
    }
  });
}
