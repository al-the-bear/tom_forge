// Copyright (c) 2026 Peter Nicolai Alexis Kyaw
// SPDX-License-Identifier: BSD-3-Clause

/// Tom Forge's composition asks the Tom Secrets Manager's office password
/// host last: after the hosts given to the composition and after every
/// extension's, so a password an application keeps itself (a KDBX Webwork
/// document's) is asked first.
///
/// - SOH-1: the secrets host is the last of `suite.officePasswords.hosts`,
///   and the suite's office module asks those hosts;
/// - SOH-2: `officeSecretsPasswords: false` leaves it out.
///
/// Composed on the real clock (`test`): the office module detects
/// LibreOffice with short processes when it is activated.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tom_forge_shell/tom_forge_shell.dart';
import 'package:tom_forge_suite/forge_suite.dart';

/// A password host of an application composed into Forge.
class _Host implements TomOfficePasswords {
  @override
  Future<String?> passwordFor(
    String document, {
    required bool toModify,
  }) async => null;

  @override
  void passwordFitted(
    String document, {
    required bool toModify,
    required bool fitted,
  }) {}
}

Future<ForgeSuite> _compose({
  required ForgeOfficePasswordHosts hosts,
  required _Host extensionHost,
  bool secrets = true,
}) async {
  final shell = DefaultShellApi.withDefaults(
    fileSystemSeed: const {},
    appName: 'secrets office host',
    navigatorKey: GlobalKey<NavigatorState>(),
    stateStore: ForgeMemoryStateStore(),
  );
  addTearDown(shell.dispose);
  return composeForgeSuite(
    shell: shell,
    workspaceRoot: '/',
    restoreApplications: false,
    modules: {ForgeSuiteModule.officeLok},
    officePasswords: hosts,
    extensions: [
      ForgeSuiteExtension(officePasswords: (_) => [extensionHost]),
    ],
    officeSecretsPasswords: secrets,
  );
}

void main() {
  test('SOH-1: the secrets host is asked last', () async {
    final forge = _Host();
    final extension = _Host();
    final suite = await _compose(
      hosts: ForgeOfficePasswordHosts([forge]),
      extensionHost: extension,
    );

    final hosts = suite.officePasswords.hosts;
    expect(hosts, hasLength(3));
    expect(hosts.take(2), [forge, extension]);
    expect(hosts.last, isA<TomSecretsOfficePasswords>());
    expect(suite.officeLokModule.passwords, same(suite.officePasswords));
  });

  test('SOH-2: officeSecretsPasswords: false leaves it out', () async {
    final extension = _Host();
    final suite = await _compose(
      hosts: ForgeOfficePasswordHosts(),
      extensionHost: extension,
      secrets: false,
    );

    expect(suite.officePasswords.hosts, [extension]);
  });
}
