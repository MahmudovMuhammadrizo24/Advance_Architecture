// The three borders between the modules, checked from the import and export
// lines of every file in lib/. Dart has no import-linter, so this small
// checker does the same job. It is used by tool/check_borders.dart and by
// test/architecture_test.dart.
import 'dart:io';

const packageName = 'hotel_booking';
const modules = {'rooms', 'reservations', 'payments', 'notifications'};

/// One import or export line inside lib/, with both ends as paths relative
/// to lib/ (for example `reservations/booking.dart`).
class Dependency {
  Dependency(this.from, this.to, this.line);

  final String from;
  final String to;
  final int line;

  String get fromModule => from.split('/').first;
  String get toModule => to.split('/').first;

  /// Code in `<module>/internal/` is that module's internal code.
  bool get toInternal {
    final parts = to.split('/');
    return parts.length > 2 && parts[1] == 'internal';
  }

  @override
  String toString() => '$from -> $to (l.$line)';
}

class BorderRule {
  const BorderRule(this.name, this.breaks);

  final String name;
  final bool Function(Dependency) breaks;
}

final rules = [
  BorderRule(
    'Reservations uses only the public contracts of other modules',
    (d) =>
        d.fromModule == 'reservations' &&
        d.toModule != 'reservations' &&
        d.toInternal,
  ),
  BorderRule(
    'Rooms does not depend on any other module',
    (d) =>
        d.fromModule == 'rooms' &&
        d.toModule != 'rooms' &&
        modules.contains(d.toModule),
  ),
  BorderRule(
    'Payments and Notifications do not depend on Reservations',
    (d) =>
        (d.fromModule == 'payments' || d.fromModule == 'notifications') &&
        d.toModule == 'reservations',
  ),
];

final _directive = RegExp(r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''');

/// Reads every .dart file under [lib] and returns its links to other files
/// of this package. `dart:` and other packages are left out.
List<Dependency> readDependencies(Directory lib) {
  final result = <Dependency>[];
  final files =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final from = file.path.substring(lib.path.length + 1).replaceAll(r'\', '/');
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final match = _directive.firstMatch(lines[i]);
      if (match == null) continue;
      final target = _resolve(from, match.group(1)!);
      if (target != null) result.add(Dependency(from, target, i + 1));
    }
  }
  return result;
}

String? _resolve(String from, String uri) {
  if (uri.startsWith('package:$packageName/')) {
    return uri.substring('package:$packageName/'.length);
  }
  if (uri.startsWith('package:') || uri.startsWith('dart:')) return null;
  return Uri.parse('/$from').resolve(uri).path.substring(1);
}

/// For each rule, the dependencies that break it (empty = the rule is kept).
Map<BorderRule, List<Dependency>> checkBorders(Directory lib) {
  final dependencies = readDependencies(lib);
  return {
    for (final rule in rules) rule: dependencies.where(rule.breaks).toList(),
  };
}
