// Tom Forge's own texts read from the assembled file (installed by
// flutter_test_config.dart) under the scope the application mounts them at
// (forgeAppScope): the counts choose their form, and the application module
// made in that scope names its actions in the file's words.
import 'package:flutter/widgets.dart' show GlobalKey, NavigatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:tom_forge_app/src/forge_app_module.dart';
import 'package:tom_forge_app/src/forge_suite.dart' show forgeAppScope;
import 'package:tom_forge_kit/tom_forge_kit.dart';
import 'package:tom_forge_shell/tom_forge_shell.dart' show DefaultShellApi;
import 'package:tom_resource_testing/tom_resource_testing.dart'
    show withAuthGrades;

void main() {
  late ForgeTextScope texts;
  setUp(() => texts = forgeInScope(forgeAppScope, ForgeTextScope.new));

  test('AT-1: the diagnostics count each kind in its form', () {
    String diagnostics(int errors, int warnings) => texts.text(
      'status.diagnosticsMessage.text',
      params: {'errors': errors, 'warnings': warnings},
    );
    expect(diagnostics(0, 0), '0 errors, 0 warnings');
    expect(diagnostics(1, 2), '1 error, 2 warnings');
    expect(diagnostics(3, 1), '3 errors, 1 warning');
  });

  test('AT-2: the notification count and the cursor position', () {
    String messages(int count) => texts.text(
      'status.notificationsMessage.text',
      params: {'count': count},
    );
    expect(messages(0), '0 messages');
    expect(messages(1), '1 message');
    expect(messages(12), '12 messages');
    expect(
      texts.text(
        'status.cursorPositionMessage.text',
        params: {'line': 3, 'column': 7},
      ),
      'Ln 3, Col 7',
    );
  });

  test('AT-3: the module made in the scope names its actions in the '
      'file\'s words, and the shell grades them under the scope', () {
    final shell = DefaultShellApi.withDefaults(
      fileSystemSeed: const {},
      appName: 'forge',
      navigatorKey: GlobalKey<NavigatorState>(),
    );
    addTearDown(shell.dispose);
    final module = forgeInScope(
      forgeAppScope,
      () => ForgeAppModule(workspaceRootUri: Uri.directory('/work')),
    )..activate(shell);
    final actions = {for (final a in module.actions) a.id: a};
    expect(actions['file.save']!.label, 'Save');
    expect(actions['tools.formatDocument']!.label, 'Format Active Document');
    expect(actions['editor.deleteLine']!.label, 'Delete Line');
    withAuthGrades({'tom_forge_app.actions.saveAction': TomAuthState.read}, () {
      expect(forgeActionAuth(actions['file.save']!), TomAuthState.read);
      expect(forgeActionAuth(actions['edit.undo']!), TomAuthState.full);
    });
  });
}
