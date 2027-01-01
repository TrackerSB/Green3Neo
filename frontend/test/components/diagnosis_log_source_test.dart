import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/diagnosis_log_source.dart';

void main() {
  test('fromFilePaths preserves groups, path order, and empty groups', () {
    const filePaths = {
      'Application': ['/logs/second.log', '/logs/first.log'],
      'Database': ['/logs/database.log'],
      'Empty': <String>[],
    };

    final snapshot = DiagnosisLogSnapshot.fromFilePaths(filePaths);

    expect(snapshot.groups.keys, ['Application', 'Database', 'Empty']);
    expect(
      snapshot.groups['Application']!.map((file) => file.path),
      ['/logs/second.log', '/logs/first.log'],
    );
    expect(
      snapshot.groups['Database']!.map((file) => file.path),
      ['/logs/database.log'],
    );
    expect(snapshot.groups['Empty'], isEmpty);
    expect(
      snapshot.groups.values
          .expand((files) => files)
          .map((file) => file.contents),
      everyElement(isEmpty),
    );
  });

  test('watchFiles emits contents for the supplied grouped file paths', () async {
    final directory = await Directory.systemTemp.createTemp(
      'diagnosis_log_source_test_',
    );
    try {
      final applicationFile = File('${directory.path}/application.log');
      final databaseFile = File('${directory.path}/database.log');
      await applicationFile.writeAsString('application log contents');
      await databaseFile.writeAsString('database log contents');

      final source = DiagnosisLogSource.watchFiles(
        filePaths: {
          'Application': [applicationFile.path],
          'Database': [databaseFile.path],
        },
      );

      expect(
        source.initialSnapshot.groups['Application']!.single.contents,
        isEmpty,
      );
      final snapshot = await source.snapshots.first;

      expect(
        snapshot.groups['Application']!.single.contents,
        'application log contents',
      );
      expect(
        snapshot.groups['Database']!.single.contents,
        'database log contents',
      );
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
