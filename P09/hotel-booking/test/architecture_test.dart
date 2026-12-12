// The border checks run with every `dart test`, so a broken border fails the
// test run even when all behaviour tests pass.
import 'dart:io';

import 'package:test/test.dart';

import '../tool/border_check.dart';

void main() {
  final results = checkBorders(Directory('lib'));

  for (final MapEntry(key: rule, value: breaks) in results.entries) {
    test('Border: ${rule.name}', () {
      expect(breaks.map((d) => '$d'), isEmpty);
    });
  }

  test('The checker sees the real imports (guards against a silent pass)', () {
    final seen = readDependencies(Directory('lib')).map((d) => '$d');
    expect(
      seen,
      contains(startsWith('reservations/booking.dart -> rooms/rooms.dart')),
    );
  });
}
