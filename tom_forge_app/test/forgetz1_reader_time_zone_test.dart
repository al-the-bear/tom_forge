// The application sets the reader's time zone beside its text install
// (lib/main.dart, tomSetReaderTimeZone), so a time a text formats reads as the
// device's local time. flutter_test_config.dart installs the application's
// assembled texts, as lib/main.dart does.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tom_core_kernel_base/tom_core_kernel_base.dart'
    show TomResourceContext, tomSetReaderTimeZone;
import 'package:tom_forge_kit/tom_forge_kit.dart';

String _two(int n) => n.toString().padLeft(2, '0');

void main() {
  tearDown(() => TomResourceContext.setTimeZone(null));

  final at = DateTime.utc(2026, 7, 15, 14, 20, 5);
  final local = at.toLocal();
  final hm = '${_two(local.hour)}:${_two(local.minute)}';

  test('FTZ-1: main sets the reader\'s zone after the text install, before '
      'the first widget', () {
    final main = File('lib/main.dart').readAsStringSync();
    final install = main.indexOf('forgeInstallTextResources(');
    final zone = main.indexOf('tomSetReaderTimeZone();');
    final run = main.indexOf('runApp(');
    expect(install, isNonNegative);
    expect(zone, greaterThan(install));
    expect(run, greaterThan(zone), reason: 'before the first widget');
  });

  test('FTZ-2: a time a text formats reads in the device\'s zone', () async {
    await tomSetReaderTimeZone();
    final text = forgeInScope(
      'tom_office_editor',
      ForgeTextScope.new,
    ).text('recovery.keptText.label', params: {'name': 'a.docx', 'time': at});
    expect(text, contains('as of $hm '));
  });
}
