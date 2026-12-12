import 'package:flutter/rendering.dart';

import 'package:data_table_2/data_table_2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/table_view.dart';
import 'package:green3neo/interface/database_api/api/models.dart';
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/main.reflectable.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(initializeReflectable);

  testWidgets("Table width follows its columns and content", (tester) async {
    final source = TableViewSource<Member>()
      ..content.add(
        TableViewSourceEntry(
          value: _createMember(surname: "Smith", city: "Town"),
          selected: false,
        ),
      );
    late BuildContext tableContext;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            tableContext = context;
            source.initialize(
              context: context,
              propertyFilter: (name) => name == "surname" || name == "city",
            );
            return Scaffold(body: TableView<Member>(tableViewSource: source));
          },
        ),
      ),
    );

    double tableMinWidth() => tester
        .widget<PaginatedDataTable2>(find.byType(PaginatedDataTable2))
        .minWidth!;

    final initialWidth = tableMinWidth();
    expect(initialWidth, greaterThan(0));

    source.content.single.value.city = "A much longer city name";
    source.content.notifyListeners();
    await tester.pump();

    final contentSizedWidth = tableMinWidth();
    expect(contentSizedWidth, greaterThan(initialWidth));

    source.initialize(
      context: tableContext,
      propertyFilter: (name) => name == "city",
    );
    source.notifyListeners();
    await tester.pump();

    expect(tableMinWidth(), lessThan(contentSizedWidth));

    source.initialize(context: tableContext);
    source.notifyListeners();
    await tester.pump();

    expectSingleLine(String value) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(value));
      expect(
        paragraph.size.height,
        lessThanOrEqualTo(paragraph.preferredLineHeight + 1),
      );
    }

    expectSingleLine("DE89370400440532013000");
    expectSingleLine("COBADEFFXXX");
  });

  testWidgets("Table columns sort rows in ascending and descending order", (
    tester,
  ) async {
    final source = TableViewSource<Member>()
      ..content.addAll([
        TableViewSourceEntry(
          value: _createMember(membershipId: 3, surname: "Smith", city: "Town"),
          selected: false,
        ),
        TableViewSourceEntry(
          value: _createMember(membershipId: 1, surname: "Adams", city: "Town"),
          selected: false,
        ),
        TableViewSourceEntry(
          value: _createMember(membershipId: 2, surname: "Brown", city: "Town"),
          selected: false,
        ),
      ]);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            source.initialize(
              context: context,
              propertyFilter: (name) =>
                  name == "surname" || name == "membershipId",
            );
            return Scaffold(body: TableView<Member>(tableViewSource: source));
          },
        ),
      ),
    );

    List<String> surnames() =>
        source.content.map((entry) => entry.value.surname).toList();

    await tester.tap(find.text("surname"));
    await tester.pumpAndSettle();
    expect(surnames(), ["Adams", "Brown", "Smith"]);

    await tester.tap(find.text("surname"));
    await tester.pumpAndSettle();
    expect(surnames(), ["Smith", "Brown", "Adams"]);

    await tester.tap(find.text("membershipId"));
    await tester.pumpAndSettle();
    expect(source.content.map((entry) => entry.value.membershipId), [1, 2, 3]);
  });

  testWidgets("Table initially sorts by its first visible column", (
    tester,
  ) async {
    final source = TableViewSource<Member>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            source.initialize(
              context: context,
              propertyFilter: (name) => name == "surname",
            );
            return Scaffold(body: TableView<Member>(tableViewSource: source));
          },
        ),
      ),
    );

    final table = tester.widget<PaginatedDataTable2>(
      find.byType(PaginatedDataTable2),
    );
    expect(table.sortColumnIndex, 0);
    expect(table.sortAscending, isTrue);

    source.content.addAll([
      TableViewSourceEntry(
        value: _createMember(surname: "Smith", city: "Town"),
        selected: false,
      ),
      TableViewSourceEntry(
        value: _createMember(surname: "Adams", city: "Town"),
        selected: false,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(source.content.map((entry) => entry.value.surname), [
      "Adams",
      "Smith",
    ]);
  });

  testWidgets("Verify common properties and behavior of table view popups",
      (tester) async {
    // FIXME Verify all SupportedTypes
    final cellValue = createDefaultValue<StringVariant>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TableViewStringCellPopup(
            initialValue: cellValue,
            isNullable: false,
            onCellValueSubmitted: (submittedValue) {},
          ),
        ),
      ),
    );

    // FIXME Verify changing text
    // FIXME Verify nullable property
    // FIXME Verify onCellValueSubmitted property

    expect(find.text(cellValue.value.toString()), findsOneWidget);
    expect(find.closeButton(), findsOneWidget);
    expect(find.text("Save"), findsOneWidget);
  });

  testWidgets("Verify behavior on (un-)setting value to null on nullable field",
      (tester) async {
    // FIXME Verify all SupportedTypes
    final initialValue = createDefaultValue<UnsupportedVariant>();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TableViewUnsupportedCellPopup(
            initialValue: initialValue,
            isNullable: true,
            onCellValueSubmitted: (submittedValue) {},
          ),
        ),
      ),
    );

    final popupFinder = find.byType(TableViewUnsupportedCellPopup);
    expect(popupFinder, findsOneWidget);

    verifyCellValue(UnsupportedVariant? expectedValue) {
      final TableViewUnsupportedCellPopup popup = tester.widget(popupFinder);
      expect(popup.initialValue, expectedValue);
      // FIXME Verify editability
    }

    final nullableCheckBoxFinder = find.byType(Checkbox);
    expect(nullableCheckBoxFinder, findsOneWidget);

    verifyCheckboxState(bool isChecked) {
      final Checkbox checkBox = tester.widget(nullableCheckBoxFinder);
      expect(checkBox.value, isChecked);
      expect(checkBox.tristate, isFalse);
      // FIXME Verify editability
    }

    verifyCellValue(initialValue);
    verifyCheckboxState(true);

    // Disable checkbox
    await tester.tap(nullableCheckBoxFinder);
    await tester.pumpAndSettle();
    verifyCellValue(initialValue);
    verifyCheckboxState(false);

    // Re-enable checkbox
    await tester.tap(nullableCheckBoxFinder);
    await tester.pumpAndSettle();
    verifyCellValue(initialValue);
    verifyCheckboxState(true);
  });

  testWidgets("Accept changed value on save", (tester) async {
    final initialValue = createDefaultValue<StringVariant>();

    int numSubmitted = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TableViewStringCellPopup(
            initialValue: initialValue,
            isNullable: true,
            onCellValueSubmitted: (submittedValue) {
              numSubmitted++;
            },
          ),
        ),
      ),
    );

    final popupFinder = find.byType(TableViewStringCellPopup);
    expect(popupFinder, findsOneWidget);

    final TableViewStringCellPopup popup = tester.widget(popupFinder);
    expect(popup.initialValue, initialValue);

    // Change popup content
    final StringVariant newValue = StringVariant("New Value");
    assert(initialValue != newValue);
    popup.currentValue.value = newValue;
    expect(popup.currentValue.value, newValue);

    // Save the change
    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();

    // Verify popup closed
    expect(find.byType(TableViewStringCellPopup), findsNothing);

    // Verify change was submitted
    expect(numSubmitted, 1);
  });

  testWidgets("Ignore saving already set value", (tester) async {
    final initialValue = createDefaultValue<StringVariant>();

    int numSubmitted = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TableViewStringCellPopup(
            initialValue: initialValue,
            isNullable: true,
            onCellValueSubmitted: (submittedValue) {
              numSubmitted++;
            },
          ),
        ),
      ),
    );

    final popupFinder = find.byType(TableViewStringCellPopup);
    expect(popupFinder, findsOneWidget);

    final TableViewStringCellPopup popup = tester.widget(popupFinder);
    expect(popup.initialValue, initialValue);

    expect(popup.currentValue.value, initialValue);

    // Save the non-change
    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();
    expect(popup.currentValue.value, initialValue);

    // Verify popup closed
    expect(find.byType(TableViewStringCellPopup), findsNothing);

    // Verify no change was submitted
    expect(numSubmitted, 0);
  });

  testWidgets("Cancelling a change does not result in a change to commit",
      (tester) async {
    final initialValue = createDefaultValue<StringVariant>();

    int numSubmitted = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TableViewStringCellPopup(
            initialValue: initialValue,
            isNullable: true,
            onCellValueSubmitted: (submittedValue) {
              numSubmitted++;
            },
          ),
        ),
      ),
    );

    final popupFinder = find.byType(TableViewStringCellPopup);
    expect(popupFinder, findsOneWidget);

    final TableViewStringCellPopup popup = tester.widget(popupFinder);
    expect(popup.initialValue, initialValue);

    expect(popup.currentValue.value, initialValue);

    // Change popup content
    final StringVariant newValue = StringVariant("New Value");
    assert(initialValue != newValue);
    popup.currentValue.value = newValue;
    expect(popup.currentValue.value, newValue);

    // Cancel the change
    await tester.tap(find.closeButton());
    await tester.pumpAndSettle();
    expect(popup.currentValue.value, initialValue);

    // Verify popup closed
    expect(find.byType(TableViewStringCellPopup), findsNothing);

    // Verify no change was submitted
    expect(numSubmitted, 0);
  });
}

Member _createMember({
  int membershipId = 1,
  required String surname,
  required String city,
}) => Member(
  membershipId: membershipId,
  prename: "Alex",
  surname: surname,
  isMale: true,
  street: "Main Street",
  houseNumber: "1",
  zipCode: "12345",
  city: city,
  isActive: true,
  isFoundingMember: false,
  isHonoraryMember: false,
  isContributionfree: false,
  iban: "DE89370400440532013000",
  bic: "COBADEFFXXX",
  hasGauEhrenzeichen: false,
  isEhrenschriftfuehrer: false,
  isEhrenvorstand: false,
  isMemberOfBoard: false,
);
