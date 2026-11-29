import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:green3neo/components/form_fields/currency_field.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets("formats EUR input and transforms it into a number", (
    tester,
  ) async {
    final formKey = GlobalKey<FormBuilderState>();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale("de"),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale("de")],
        home: Scaffold(
          body: FormBuilder(key: formKey, child: CurrencyField()),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), "123456");
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(formKey.currentState!.fields["currency"]!.value, "1.234,56");

    formKey.currentState!.save();
    expect(
      formKey.currentState!.getTransformedValue("currency", fromSaved: true),
      1234.56,
    );
  });
}
