import 'dart:async';

import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/form_fields/async_validation_scope.dart';
import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

Widget _buildForm(
  Future<bool> Function(String) validator, {
  GlobalKey<AsyncValidationScopeState>? scopeKey,
  Future<String> Function(String, String)? inputTransformer,
  Locale? locale,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) {
        Localizer.instance.init(context);
        return Scaffold(
          body: AsyncValidationScope(
            key: scopeKey,
            child: FormBuilder(
              child: Column(
                children: [
                  AsyncValidatedTextField(
                    name: "testField",
                    decoration: const InputDecoration(labelText: "Test"),
                    validator: validator,
                    inputTransformer: inputTransformer,
                    invalidMessage: () => "Invalid test field",
                  ),
                  const TextField(),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

void main() {
  testWidgets("validates the field when focus is lost", (tester) async {
    final validatedValues = <String>[];
    await tester.pumpWidget(
      _buildForm((value) async {
        validatedValues.add(value);
        return false;
      }),
    );

    final input = find.byType(EditableText);
    await tester.tap(input.first);
    await tester.enterText(input.first, "bad value");
    await tester.pump();
    await tester.tap(input.last);
    await tester.pumpAndSettle();

    expect(validatedValues, ["bad value"]);
    expect(find.text("Invalid test field"), findsOneWidget);
  });

  testWidgets("reuses pending and successful input transformations", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    final transformResponse = Completer<String>();
    final transformedValues = <String>[];
    var transformationCount = 0;
    await tester.pumpWidget(
      _buildForm(
        (value) async {
          transformedValues.add(value);
          return true;
        },
        scopeKey: scopeKey,
        inputTransformer: (value, _) {
          transformationCount++;
          return transformResponse.future;
        },
      ),
    );

    final input = find.byType(EditableText).first;
    await tester.tap(input);
    await tester.enterText(input, "same input");
    await tester.pump();
    expect(transformationCount, 1);

    final pendingValidation = scopeKey.currentState!.validateAll();
    await tester.pump();
    expect(transformationCount, 1);

    transformResponse.complete("same input");
    expect(await pendingValidation, isTrue);
    await tester.pumpAndSettle();

    expect(await scopeKey.currentState!.validateAll(), isTrue);
    expect(transformationCount, 1);
    expect(transformedValues, ["same input", "same input"]);
  });

  testWidgets("reports transformation failures and retries on validation", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    var transformationCount = 0;
    var validationCount = 0;
    await tester.pumpWidget(
      _buildForm(
        (_) async {
          validationCount++;
          return true;
        },
        scopeKey: scopeKey,
        inputTransformer: (value, _) {
          transformationCount++;
          return Future.error(StateError("transformation failed"));
        },
      ),
    );

    await tester.enterText(find.byType(EditableText).first, "input");
    await tester.pumpAndSettle();
    expect(
      find.text("Could not validate this value. Please try again."),
      findsOneWidget,
    );
    expect(transformationCount, 1);

    expect(await scopeKey.currentState!.validateAll(), isFalse);
    await tester.pumpAndSettle();
    expect(transformationCount, 2);
    expect(validationCount, 0);
    expect(
      find.text("Could not validate this value. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets("ignores an outdated transformation failure", (tester) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    final oldTransformResponse = Completer<String>();
    final transformedValues = <String>[];
    var transformationCount = 0;
    await tester.pumpWidget(
      _buildForm(
        (value) async {
          transformedValues.add(value);
          return true;
        },
        scopeKey: scopeKey,
        inputTransformer: (value, _) {
          transformationCount++;
          return value == "old input"
              ? oldTransformResponse.future
              : Future.value(value);
        },
      ),
    );

    final input = find.byType(EditableText).first;
    await tester.tap(input);
    await tester.enterText(input, "old input");
    await tester.pump();
    final oldValidation = scopeKey.currentState!.validateAll();
    await tester.pump();

    await tester.enterText(input, "new input");
    await tester.pump();
    oldTransformResponse.completeError(StateError("old transformation failed"));

    expect(await oldValidation, isFalse);
    await tester.pumpAndSettle();
    expect(find.text("Invalid test field"), findsNothing);
    expect(transformationCount, 2);

    expect(await scopeKey.currentState!.validateAll(), isTrue);
    expect(transformedValues, ["new input"]);
    expect(find.text("Invalid test field"), findsNothing);
  });

  testWidgets("passes the resolved UI locale to the input transformer", (
    tester,
  ) async {
    String? receivedLocale;
    await tester.pumpWidget(
      _buildForm(
        (_) async => true,
        locale: const Locale("de"),
        inputTransformer: (value, locale) async {
          receivedLocale = locale;
          return value;
        },
      ),
    );

    await tester.enterText(find.byType(EditableText).first, "text");
    await tester.pumpAndSettle();

    expect(receivedLocale, "de");
  });

  testWidgets("ignores an outdated validation response", (tester) async {
    final responses = <Completer<bool>>[];
    final validatedValues = <String>[];
    await tester.pumpWidget(
      _buildForm((value) {
        validatedValues.add(value);
        final response = Completer<bool>();
        responses.add(response);
        return response.future;
      }),
    );

    final input = find.byType(EditableText);
    await tester.tap(input.first);
    await tester.enterText(input.first, "old value");
    await tester.pump();
    await tester.tap(input.last);
    await tester.pump();

    await tester.tap(input.first);
    await tester.enterText(input.first, "current value");
    await tester.pump();
    await tester.tap(input.last);
    await tester.pump();

    expect(validatedValues, ["old value", "current value"]);
    responses[0].complete(false);
    await tester.pump();
    expect(find.text("Invalid test field"), findsNothing);

    responses[1].complete(true);
    await tester.pumpAndSettle();
    expect(find.text("Invalid test field"), findsNothing);
  });

  testWidgets("scope validates all registered fields", (tester) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    final validatedValues = <String>[];
    await tester.pumpWidget(
      _buildForm((value) async {
        validatedValues.add(value);
        return false;
      }, scopeKey: scopeKey),
    );

    final isValid = await scopeKey.currentState!.validateAll();
    await tester.pump();

    expect(isValid, isFalse);
    expect(validatedValues, [""]);
    expect(find.text("Invalid test field"), findsOneWidget);
  });

  testWidgets("scope succeeds when every registered field is valid", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    await tester.pumpWidget(_buildForm((_) async => true, scopeKey: scopeKey));

    expect(await scopeKey.currentState!.validateAll(), isTrue);
    await tester.pump();
    expect(find.text("Invalid test field"), findsNothing);
  });

  testWidgets("scope returns false when no fields are registered", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncValidationScope(
          key: scopeKey,
          child: const FormBuilder(child: SizedBox()),
        ),
      ),
    );

    expect(await scopeKey.currentState!.validateAll(), isFalse);
  });

  testWidgets("validation failures are reported as unavailable", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    await tester.pumpWidget(
      _buildForm(
        (_) async => throw StateError("validation failed"),
        scopeKey: scopeKey,
      ),
    );

    expect(await scopeKey.currentState!.validateAll(), isFalse);
    await tester.pump();
    expect(
      find.text("Could not validate this value. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets("ignores a validation response after the field is disposed", (
    tester,
  ) async {
    final scopeKey = GlobalKey<AsyncValidationScopeState>();
    final response = Completer<bool>();
    await tester.pumpWidget(
      _buildForm((_) => response.future, scopeKey: scopeKey),
    );

    final validation = scopeKey.currentState!.validateAll();
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncValidationScope(
          key: scopeKey,
          child: const FormBuilder(child: SizedBox()),
        ),
      ),
    );

    response.complete(false);
    expect(await validation, isFalse);
    await tester.pump();
    expect(find.text("Invalid test field"), findsNothing);
  });
}
