import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/diagnosis_column.dart';
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('sorts file paths and shows entries from selected files', (
    tester,
  ) async {
    final logs = await _createLogs();
    addTearDown(() => _disposeLogs(tester, logs.directory));

    await _pumpDiagnosisColumn(tester, logs);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Application'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(logs.firstPath), findsOneWidget);
    expect(find.text(logs.secondPath), findsOneWidget);
    expect(find.text('first entry'), findsOneWidget);
    expect(find.text('second entry'), findsOneWidget);

    final filePaths = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .map((tile) => (tile.title as SelectableText).data)
        .toList();
    expect(filePaths, [logs.firstPath, logs.secondPath]);
  });

  testWidgets('unchecking a file hides only its log entries', (tester) async {
    final logs = await _createLogs();
    addTearDown(() => _disposeLogs(tester, logs.directory));

    await _pumpDiagnosisColumn(tester, logs);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Application'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));

    final firstFileCheckbox = find.byWidgetPredicate(
      (widget) =>
          widget is CheckboxListTile &&
          widget.title is SelectableText &&
          (widget.title as SelectableText).data == logs.firstPath,
    );
    await tester.tap(firstFileCheckbox);
    await tester.pumpAndSettle();

    expect(find.text('first entry'), findsNothing);
    expect(find.text('second entry'), findsOneWidget);
  });
}

Future<_Logs> _createLogs() async {
  final directory = await Directory.systemTemp.createTemp(
    'diagnosis_column_test_',
  );
  final firstPath = '${directory.path}/first.log';
  final secondPath = '${directory.path}/second.log';
  await File(firstPath).writeAsString(_logLine('INFO', 'first entry'));
  await File(secondPath).writeAsString(_logLine('ERROR', 'second entry'));
  return _Logs(directory, firstPath, secondPath);
}

String _logLine(String level, String message) =>
    '{"level":"$level","timestamp":"2026-01-01 10:00:00 +00:00",'
    '"text":"$message","module_path":"app::test",'
    '"file":"test.rs","line":"12","thread":"main"}\n';

Future<void> _pumpDiagnosisColumn(WidgetTester tester, _Logs logs) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          Localizer.instance.init(context);
          return Scaffold(
            body: DiagnosisColumn(
              filePaths: {
                'Application': [logs.secondPath, logs.firstPath],
              },
              directoryPaths: [logs.directory.path],
            ),
          );
        },
      ),
    ),
  );
}

Future<void> _disposeLogs(WidgetTester tester, Directory directory) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await directory.delete(recursive: true);
}

class _Logs {
  const _Logs(this.directory, this.firstPath, this.secondPath);

  final Directory directory;
  final String firstPath;
  final String secondPath;
}
