import 'dart:async';

import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:green3neo/components/form_fields/async_validation_scope.dart';
import 'package:green3neo/localizer.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

final _logger = Logger("async_validated_text_field");

sealed class _TransformationState {
  const _TransformationState();
}

final class _NoTransformation extends _TransformationState {
  const _NoTransformation();
}

final class _TransformationPending extends _TransformationState {
  final String input;
  final String locale;
  final Future<String> future;

  const _TransformationPending({
    required this.input,
    required this.locale,
    required this.future,
  });
}

final class _TransformationSuccess extends _TransformationState {
  final String input;
  final String locale;
  final String value;

  const _TransformationSuccess({
    required this.input,
    required this.locale,
    required this.value,
  });
}

final class _TransformationFailure extends _TransformationState {
  final String input;

  const _TransformationFailure({required this.input});
}

class AsyncValidatedTextFieldState extends State<AsyncValidatedTextField> {
  final FocusNode _focusNode = FocusNode();
  int _validationRequestId = 0;
  int _transformationRequestId = 0;
  String? _locale;
  _TransformationState _transformationState = const _NoTransformation();
  AsyncValidationScopeState? _validationScope;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).toLanguageTag();
    if (_locale != locale) {
      _locale = locale;
      _transformationRequestId++;
      _transformationState = const _NoTransformation();
      final value =
          FormBuilder.of(context)?.fields[widget.name]?.value as String?;
      if (value != null && widget.inputTransformer != null) {
        unawaited(
          _transformInput(value)
              .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        );
      }
    }
    final validationScope = AsyncValidationScope.maybeOf(context);
    if (!identical(validationScope, _validationScope)) {
      _validationScope?.unregister(this);
      _validationScope = validationScope;
      _validationScope?.register(this, validateAsync);
    }
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) {
      unawaited(_validateCurrentValue().then<void>((_) {}));
    }
  }

  void _onChanged(String? value) {
    _validationRequestId++;
    if (widget.inputTransformer == null) {
      return;
    }

    final input = value ?? "";
    unawaited(
      _transformInput(input)
          .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
  }

  Future<bool> validateAsync() => _validateCurrentValue();

  Future<bool> _validateCurrentValue() async {
    final formState = FormBuilder.of(context);
    final fieldState = formState?.fields[widget.name];
    if (formState == null || fieldState == null) {
      return false;
    }

    final value = fieldState.value as String? ?? "";
    final validationRequestId = ++_validationRequestId;

    late final String validationValue;
    try {
      validationValue = await _transformInput(value);
    } catch (_) {
      if (_isCurrentValidation(
        formState,
        fieldState,
        value,
        validationRequestId,
      )) {
        fieldState.invalidate(
          Localizer.instance.text((l) => l.validationUnavailable),
          shouldFocus: false,
        );
      }
      return false;
    }

    bool isValid;
    try {
      isValid = await widget.validator(validationValue);
    } catch (error, stackTrace) {
      _logger.severe("Asynchronous field validation failed", error, stackTrace);
      if (_isCurrentValidation(
        formState,
        fieldState,
        value,
        validationRequestId,
      )) {
        fieldState.invalidate(
          Localizer.instance.text((l) => l.validationUnavailable),
          shouldFocus: false,
        );
      }
      return false;
    }

    if (!_isCurrentValidation(
      formState,
      fieldState,
      value,
      validationRequestId,
    )) {
      return false;
    }

    if (isValid) {
      fieldState.validate(clearCustomError: true, focusOnInvalid: false);
    } else {
      fieldState.invalidate(widget.invalidMessage(), shouldFocus: false);
    }
    return isValid;
  }

  Future<String> _transformInput(String value) {
    final inputTransformer = widget.inputTransformer;
    if (inputTransformer == null) {
      return Future.value(value);
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final currentState = _transformationState;
    if (currentState is _TransformationPending &&
        currentState.input == value &&
        currentState.locale == locale) {
      return currentState.future;
    }
    if (currentState is _TransformationSuccess &&
        currentState.input == value &&
        currentState.locale == locale) {
      return Future.value(currentState.value);
    }

    final requestId = ++_transformationRequestId;
    final future = Future<String>.sync(() => inputTransformer(value, locale))
        .then(
          (String transformedValue) {
            if (_isCurrentTransformation(value, locale, requestId)) {
              setState(() {
                _transformationState = _TransformationSuccess(
                  input: value,
                  locale: locale,
                  value: transformedValue,
                );
              });
            }
            return transformedValue;
          },
          onError: (Object error, StackTrace stackTrace) {
            if (_isCurrentTransformation(value, locale, requestId)) {
              setState(() {
                _transformationState = _TransformationFailure(input: value);
              });
            }
            _logger.severe(
              "Asynchronous field transformation failed",
              error,
              stackTrace,
            );
            Error.throwWithStackTrace(error, stackTrace);
          },
        );
    setState(() {
      _transformationState = _TransformationPending(
        input: value,
        locale: locale,
        future: future,
      );
    });
    return future;
  }

  bool _isCurrentTransformation(String value, String locale, int requestId) {
    final state = _transformationState;
    if (!mounted ||
        _transformationRequestId != requestId ||
        Localizations.localeOf(context).toLanguageTag() != locale ||
        state is! _TransformationPending ||
        state.input != value ||
        state.locale != locale) {
      return false;
    }
    final currentValue =
        FormBuilder.of(context)?.fields[widget.name]?.value as String? ?? "";
    return currentValue == value;
  }

  String? _transformedInputForValueTransformer(String? value) {
    if (value == null || widget.inputTransformer == null) {
      return value;
    }
    final state = _transformationState;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return state is _TransformationSuccess &&
            state.input == value &&
            state.locale == locale
        ? state.value
        : null;
  }

  bool _isCurrentValidation(
    FormBuilderState formState,
    FormBuilderFieldState<FormBuilderField<dynamic>, dynamic> fieldState,
    String value,
    int validationRequestId,
  ) {
    return mounted &&
        _validationRequestId == validationRequestId &&
        identical(formState.fields[widget.name], fieldState) &&
        (fieldState.value as String? ?? "") == value;
  }

  @override
  Widget build(BuildContext context) {
    final state = _transformationState;
    final String? transformationFeedback;
    if (state is _TransformationFailure) {
      transformationFeedback = Localizer.instance.text(
        (l) => l.validationUnavailable,
      );
    } else if (state is _TransformationSuccess && state.value != state.input) {
      transformationFeedback = Localizer.instance.text(
        (l) => l.transformedValuePreview(value: state.value),
      );
    } else {
      transformationFeedback = null;
    }

    return FormBuilderTextField(
      name: widget.name,
      decoration: widget.decoration.copyWith(
        helperText: transformationFeedback,
      ),
      focusNode: _focusNode,
      onChanged: _onChanged,
      valueTransformer: (String? value) => widget.valueTransformer?.call(
        _transformedInputForValueTransformer(value),
      ),
    );
  }

  @override
  void dispose() {
    _validationScope?.unregister(this);
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }
}

class AsyncValidatedTextField extends StatefulWidget {
  final String name;
  final InputDecoration decoration;
  final Future<bool> Function(String) validator;
  final Future<String> Function(String, String)? inputTransformer;
  final String Function() invalidMessage;
  final dynamic Function(String?)? valueTransformer;

  const AsyncValidatedTextField({
    required this.name,
    required this.decoration,
    required this.validator,
    required this.invalidMessage,
    this.inputTransformer,
    this.valueTransformer,
    super.key,
  });

  @override
  AsyncValidatedTextFieldState createState() => AsyncValidatedTextFieldState();
}
