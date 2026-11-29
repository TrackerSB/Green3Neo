import 'package:material_ui/material_ui.dart';

class AsyncValidationScopeState extends State<AsyncValidationScope> {
  final Map<Object, Future<bool> Function()> _validators = {};

  void register(Object field, Future<bool> Function() validator) {
    _validators[field] = validator;
  }

  void unregister(Object field) {
    _validators.remove(field);
  }

  Future<bool> validateAll() async {
    final validators = _validators.values.toList(growable: false);
    if (validators.isEmpty) {
      return false;
    }

    final results = await Future.wait(validators.map((validate) => validate()));
    return results.every((isValid) => isValid);
  }

  @override
  Widget build(BuildContext context) {
    return _AsyncValidationScopeInherited(scope: this, child: widget.child);
  }
}

class AsyncValidationScope extends StatefulWidget {
  final Widget child;

  const AsyncValidationScope({required this.child, super.key});

  static AsyncValidationScopeState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_AsyncValidationScopeInherited>()
        ?.scope;
  }

  @override
  AsyncValidationScopeState createState() => AsyncValidationScopeState();
}

class _AsyncValidationScopeInherited extends InheritedWidget {
  final AsyncValidationScopeState scope;

  const _AsyncValidationScopeInherited({
    required this.scope,
    required super.child,
  });

  @override
  bool updateShouldNotify(_AsyncValidationScopeInherited oldWidget) =>
      scope != oldWidget.scope;
}
