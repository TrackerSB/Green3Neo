import 'dart:async';

import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green3neo/components/form_fields/async_validation_scope.dart';
import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:material_ui/material_ui.dart';

Widget _buildForm(
  Future<bool> Function(String) validator, {
  GlobalKey<AsyncValidationScopeState>? scopeKey,
}) {
  return MaterialApp(
    home: Scaffold(
      body: AsyncValidationScope(
        key: scopeKey,
        child: FormBuilder(
          child: Column(
            children: [
              AsyncValidatedTextField(
                name: "testField",
                decoration: const InputDecoration(labelText: "Test"),
                validator: validator,
                invalidMessage: () => "Invalid test field",
              ),
              const TextField(),
            ],
          ),
        ),
      ),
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
    expect(find.text("No localization available"), findsOneWidget);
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
