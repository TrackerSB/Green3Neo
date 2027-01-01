import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/diagnosis_column.dart';
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('sorts file paths and shows entries from selected files', (
    tester,
  ) async {
    final logs = _createLogs();

    await _pumpDiagnosisColumn(tester, logs);
    await tester.pump();
    await tester.tap(find.text('Application'));
    await tester.pump(const Duration(milliseconds: 300));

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
    final logs = _createLogs();

    await _pumpDiagnosisColumn(tester, logs);
    await tester.pump();
    await tester.tap(find.text('Application'));
    await tester.pump(const Duration(milliseconds: 300));

    final firstFileCheckbox = find.byWidgetPredicate(
      (widget) =>
          widget is CheckboxListTile &&
          widget.title is SelectableText &&
          (widget.title as SelectableText).data == logs.firstPath,
    );
    tester.widget<CheckboxListTile>(firstFileCheckbox).onChanged!(false);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('first entry'), findsNothing);
    expect(find.text('second entry'), findsOneWidget);
  });
}

_Logs _createLogs() => const _Logs('/logs/first.log', '/logs/second.log', {
  '/logs/first.log':
      '{"level":"INFO","timestamp":"2026-01-01 10:00:00 +00:00",'
      '"text":"first entry","module_path":"app::test",'
      '"file":"test.rs","line":"12","thread":"main"}\n',
  '/logs/second.log':
      '{"level":"ERROR","timestamp":"2026-01-01 10:00:00 +00:00",'
      '"text":"second entry","module_path":"app::test",'
      '"file":"test.rs","line":"12","thread":"main"}\n',
});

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
              directoryPaths: const [],
              contentsStream: Stream.value(logs.contents),
            ),
          );
        },
      ),
    ),
  );
}

class _Logs {
  const _Logs(this.firstPath, this.secondPath, this.contents);

  final String firstPath;
  final String secondPath;
  final Map<String, String> contents;
}
