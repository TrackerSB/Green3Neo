import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/diagnosis_column.dart';
import 'package:green3neo/components/diagnosis_log_source.dart';
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('sorts file paths and shows entries from selected files', (
    tester,
  ) async {
    final logs = _createLogs();

    await _pumpDiagnosisColumn(tester, logs.source);
    await tester.pump();
    await tester.tap(find.text('Application'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(_firstPath), findsOneWidget);
    expect(find.text(_secondPath), findsOneWidget);
    expect(find.text('first entry'), findsOneWidget);
    expect(find.text('second entry'), findsOneWidget);

    final filePaths = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .map((tile) => (tile.title as SelectableText).data)
        .toList();
    expect(filePaths, [_firstPath, _secondPath]);
  });

  testWidgets('unchecking a file hides only its log entries', (tester) async {
    final logs = _createLogs();

    await _pumpDiagnosisColumn(tester, logs.source);
    await tester.pump();
    await tester.tap(find.text('Application'));
    await tester.pump(const Duration(milliseconds: 300));

    final firstFileCheckbox = find.byWidgetPredicate(
      (widget) =>
          widget is CheckboxListTile &&
          widget.title is SelectableText &&
          (widget.title as SelectableText).data == _firstPath,
    );
    tester.widget<CheckboxListTile>(firstFileCheckbox).onChanged!(false);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('first entry'), findsNothing);
    expect(find.text('second entry'), findsOneWidget);
  });
}

const _firstPath = '/logs/first.log';
const _secondPath = '/logs/second.log';

_Logs _createLogs() =>
    _Logs(DiagnosisLogSource.fromSnapshot(snapshot: _sampleSnapshot));

const _sampleSnapshot = DiagnosisLogSnapshot({
  'Application': [
    DiagnosisLogFile(
      path: _firstPath,
      contents:
          '{"level":"INFO","timestamp":"2026-01-01 10:00:00 +00:00",'
          '"text":"first entry","module_path":"app::test",'
          '"file":"test.rs","line":"12","thread":"main"}\n',
    ),
    DiagnosisLogFile(
      path: _secondPath,
      contents:
          '{"level":"ERROR","timestamp":"2026-01-01 10:00:00 +00:00",'
          '"text":"second entry","module_path":"app::test",'
          '"file":"test.rs","line":"12","thread":"main"}\n',
    ),
  ],
});

Future<void> _pumpDiagnosisColumn(
  WidgetTester tester,
  DiagnosisLogSource source,
) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          Localizer.instance.init(context);
          return Scaffold(body: DiagnosisColumn(source: source));
        },
      ),
    ),
  );
}

class _Logs {
  const _Logs(this.source);

  final DiagnosisLogSource source;
}
