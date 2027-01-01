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

  testWidgets('uses the diagnosis icons for debug, trace, and unknown levels', (
    tester,
  ) async {
    final source = DiagnosisLogSource.fromSnapshot(
      snapshot: const DiagnosisLogSnapshot({
        'Levels': [
          DiagnosisLogFile(
            path: _firstPath,
            contents:
                '{"level":"DEBUG","text":"debug entry"}\n'
                '{"level":"TRACE","text":"trace entry"}\n'
                '{"level":"CUSTOM","text":"unknown entry"}\n',
          ),
        ],
      }),
    );

    await _pumpDiagnosisColumn(tester, source);
    await _selectAllFiles(tester, {'Levels': [_firstPath]});

    expect(find.text('debug entry'), findsOneWidget);
    expect(find.text('trace entry'), findsOneWidget);
    expect(find.text('unknown entry'), findsOneWidget);
    expect(_leadingIcon(tester, 'debug entry'), Icons.bug_report_outlined);
    expect(_leadingIcon(tester, 'trace entry'), Icons.search);
    expect(_leadingIcon(tester, 'unknown entry'), Icons.article_outlined);
  });

  testWidgets('toggling a file group hides and restores only its entries', (
    tester,
  ) async {
    const groups = {
      'Application': [_firstPath],
      'Database': [_secondPath],
    };
    final source = DiagnosisLogSource.fromSnapshot(
      snapshot: const DiagnosisLogSnapshot({
        'Application': [
          DiagnosisLogFile(
            path: _firstPath,
            contents: '{"level":"INFO","text":"application entry"}\n',
          ),
        ],
        'Database': [
          DiagnosisLogFile(
            path: _secondPath,
            contents: '{"level":"INFO","text":"database entry"}\n',
          ),
        ],
      }),
    );

    await _pumpDiagnosisColumn(tester, source);
    await _selectAllFiles(tester, groups);

    _toggleGroup(tester, 'Application', false);
    await tester.pump();

    expect(find.text('application entry'), findsNothing);
    expect(find.text('database entry'), findsOneWidget);

    _toggleGroup(tester, 'Application', true);
    await tester.pump();

    expect(find.text('application entry'), findsOneWidget);
    expect(find.text('database entry'), findsOneWidget);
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

Future<void> _selectAllFiles(
  WidgetTester tester,
  Map<String, List<String>> groups,
) async {
  for (final group in groups.entries) {
    await tester.tap(find.text(group.key));
    await tester.pump();
    for (final path in group.value) {
      final fileCheckbox = find.byWidgetPredicate(
        (widget) =>
            widget is CheckboxListTile &&
            widget.title is SelectableText &&
            (widget.title as SelectableText).data == path,
      );
      tester.widget<CheckboxListTile>(fileCheckbox).onChanged!(true);
    }
  }
  await tester.pump();
}

void _toggleGroup(WidgetTester tester, String group, bool selected) {
  final tile = tester.widget<ExpansionTile>(
    find.ancestor(of: find.text(group), matching: find.byType(ExpansionTile)),
  );
  (tile.leading as Checkbox).onChanged!(selected);
}

IconData? _leadingIcon(WidgetTester tester, String message) {
  final tile = tester.widget<ExpansionTile>(
    find.widgetWithText(ExpansionTile, message),
  );
  return (tile.leading as Icon).icon;
}

class _Logs {
  const _Logs(this.source);

  final DiagnosisLogSource source;
}
