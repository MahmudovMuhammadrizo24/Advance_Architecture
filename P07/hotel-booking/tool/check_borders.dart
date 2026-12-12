// Run from the hotel-booking folder:  dart run tool/check_borders.dart
// Exit code 0 when all three borders are kept, 1 when any is broken.
import 'dart:io';

import 'border_check.dart';

void main() {
  final lib = Directory('lib');
  final dependencies = readDependencies(lib);
  final results = checkBorders(lib);
  final broken = results.entries.where((e) => e.value.isNotEmpty).toList();

  final files = lib
      .listSync(recursive: true)
      .where((f) => f is File && f.path.endsWith('.dart'))
      .length;
  print('Analyzed $files files, ${dependencies.length} dependencies.');
  print('');

  for (final MapEntry(key: rule, value: breaks) in broken) {
    print('BROKEN: ${rule.name}');
    for (final dependency in breaks) {
      print(
        '  ${dependency.fromModule} is not allowed to import '
        '${dependency.to}:',
      );
      print('  - $dependency');
    }
    print('');
  }

  for (final MapEntry(key: rule, value: breaks) in results.entries) {
    print('${rule.name} ${breaks.isEmpty ? 'KEPT' : 'BROKEN'}');
  }
  print('');
  print(
    'Borders: ${results.length - broken.length} kept, '
    '${broken.length} broken.',
  );
  exitCode = broken.isEmpty ? 0 : 1;
}
