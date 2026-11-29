import 'dart:async';

import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:green3neo/components/form_fields/async_validation_scope.dart';
import 'package:green3neo/localizer.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

final _logger = Logger("async_validated_text_field");

class AsyncValidatedTextFieldState extends State<AsyncValidatedTextField> {
  final FocusNode _focusNode = FocusNode();
  int _validationRequestId = 0;
  AsyncValidationScopeState? _validationScope;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  void _onChanged(String? _) {
    _validationRequestId++;
  }

  Future<bool> validateAsync() => _validateCurrentValue();

  Future<bool> _validateCurrentValue() async {
    final formState = FormBuilder.of(context);
    final fieldState = formState?.fields[widget.name];
    if (formState == null || fieldState == null) {
      return false;
    }

    final value = fieldState.value as String? ?? "";
    final requestId = ++_validationRequestId;

    bool isValid;
    try {
      isValid = await widget.validator(value);
    } catch (error, stackTrace) {
      _logger.severe("Asynchronous field validation failed", error, stackTrace);
      if (_isCurrentRequest(formState, fieldState, value, requestId)) {
        fieldState.invalidate(
          Localizer.instance.text((l) => l.validationUnavailable),
          shouldFocus: false,
        );
      }
      return false;
    }

    if (!_isCurrentRequest(formState, fieldState, value, requestId)) {
      return false;
    }

    if (isValid) {
      fieldState.validate(clearCustomError: true, focusOnInvalid: false);
    } else {
      fieldState.invalidate(widget.invalidMessage(), shouldFocus: false);
    }
    return isValid;
  }

  bool _isCurrentRequest(
    FormBuilderState formState,
    FormBuilderFieldState<FormBuilderField<dynamic>, dynamic> fieldState,
    String value,
    int requestId,
  ) {
    return mounted &&
        _validationRequestId == requestId &&
        identical(formState.fields[widget.name], fieldState) &&
        (fieldState.value as String? ?? "") == value;
  }

  @override
  Widget build(BuildContext context) {
    return FormBuilderTextField(
      name: widget.name,
      decoration: widget.decoration,
      focusNode: _focusNode,
      onChanged: _onChanged,
      valueTransformer: widget.valueTransformer,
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
  final String Function() invalidMessage;
  final dynamic Function(String?)? valueTransformer;

  const AsyncValidatedTextField({
    required this.name,
    required this.decoration,
    required this.validator,
    required this.invalidMessage,
    this.valueTransformer,
    super.key,
  });

  @override
  AsyncValidatedTextFieldState createState() => AsyncValidatedTextFieldState();
}
