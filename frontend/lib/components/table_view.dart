import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:data_table_2/data_table_2.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:green3neo/localizer.dart';
import 'package:green3neo/reflectable.dart';
import 'package:listen_it/listen_it.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reflectable/mirrors.dart';
import 'package:watch_it/watch_it.dart';

part 'table_view.freezed.dart';

// FIXME Determine DART file name automatically
final _logger = Logger("table_view");

typedef CellValueHandler<CellType extends SupportedType?> = void Function(
  CellType?,
);
typedef ObjectValueGetter<DataObject, CellType extends SupportedType?> =
    CellType? Function(DataObject);
typedef ObjectValueSetter<DataObject, CellType extends SupportedType?> =
    void Function(DataObject, CellType?);
typedef ObjectChangeHandler<DataObject> = void Function(
  DataObject,
  String,
  SupportedType?,
  SupportedType?,
);
typedef DataCellGenerator<DataObject> = DataCell Function(DataObject);

@Freezed()
sealed class SupportedType with _$SupportedType {
  const SupportedType._();

  const factory SupportedType.int(int value) = IntVariant;
  const factory SupportedType.string(String value) = StringVariant;
  const factory SupportedType.bool(bool value) = BoolVariant;
  const factory SupportedType.unsupported(dynamic value) = UnsupportedVariant;
}

CellType createDefaultValue<CellType extends SupportedType>() {
  if (CellType == IntVariant) {
    return const SupportedType.int(0) as CellType;
  }
  if (CellType == StringVariant) {
    return const SupportedType.string("") as CellType;
  }
  if (CellType == BoolVariant) {
    return const SupportedType.bool(false) as CellType;
  }
  if (CellType == UnsupportedVariant) {
    return const SupportedType.unsupported(null) as CellType;
  }

  _logger.warning("Unsupported cell type $CellType");
  return const SupportedType.unsupported(null) as CellType;
}

Widget _createCellPopup<CellType extends SupportedType>(
  CellType? initialValue,
  bool isNullableType,
  CellValueHandler<CellType?> onCellValueSubmitted,
) {
  return switch (createDefaultValue<CellType>()) {
    IntVariant(value: final int _) => TableViewIntCellPopup(
      initialValue: initialValue as IntVariant?,
      isNullable: isNullableType,
      onCellValueSubmitted:
          onCellValueSubmitted as CellValueHandler<IntVariant?>,
    ),
    StringVariant(value: final String _) => TableViewStringCellPopup(
      initialValue: initialValue as StringVariant?,
      isNullable: isNullableType,
      onCellValueSubmitted:
          onCellValueSubmitted as CellValueHandler<StringVariant?>,
    ),
    BoolVariant(value: final bool _) => TableViewBoolCellPopup(
      initialValue: initialValue as BoolVariant?,
      isNullable: isNullableType,
      onCellValueSubmitted:
          onCellValueSubmitted as CellValueHandler<BoolVariant?>,
    ),
    UnsupportedVariant(value: final dynamic _) => TableViewUnsupportedCellPopup(
      initialValue: initialValue as UnsupportedVariant?,
      isNullable: isNullableType,
      onCellValueSubmitted:
          onCellValueSubmitted as CellValueHandler<UnsupportedVariant?>,
    ),
  };
}

DataCellGenerator<DataObject> _createDataCellGeneratorForColumn<
  DataObject extends Object,
  CellType extends SupportedType
>(
  BuildContext context,
  VariableMirror variableMirror,
  ObjectChangeHandler<DataObject>? onObjectValueChanged,
) {
  dynamic constructor;
  switch (variableMirror.type.reflectedType) {
    case String:
      constructor = SupportedType.string;
      break;
    case bool:
      constructor = SupportedType.bool;
      break;
    case int:
      constructor = SupportedType.int;
      break;
    default:
      constructor = SupportedType.unsupported;
      break;
  }

  CellType? getObjectValue(DataObject object) {
    var value = reflectableMarker
        .reflect(object)
        .invokeGetter(variableMirror.simpleName);
    if (value == null) {
      return null;
    }

    return constructor(value);
  }

  DataCell createDataCellFromObject(DataObject object) {
    final currentCellValue = ValueNotifier<CellType?>(getObjectValue(object));

    final bool isNullableType = variableMirror.type.isNullable;
    final bool isFinal = variableMirror.isFinal;

    void onCellValueSubmitted(CellType? newCellValue) {
      final CellType? previousCellValue = currentCellValue.value;
      currentCellValue.value = newCellValue;
      // FIXME Is the setter result required for anything?
      // ignore: unused_local_variable
      final setterResult = reflectableMarker
          .reflect(object)
          .invokeSetter(variableMirror.simpleName, newCellValue?.value);
      onObjectValueChanged!(
        object,
        variableMirror.simpleName,
        previousCellValue,
        newCellValue,
      );
    }

    return DataCell(
      TableViewCell<CellType>(cellValueState: currentCellValue),
      onTap: isFinal || (onObjectValueChanged == null)
          ? null
          : () {
              showGeneralDialog(
                context: context,
                pageBuilder: (context, animation, secondaryAnimation) {
                  return Dialog(
                    child: _createCellPopup<CellType>(
                      currentCellValue.value,
                      isNullableType,
                      onCellValueSubmitted,
                    ),
                  );
                },
              );
            },
    );
  }

  return createDataCellFromObject;
}

Map<String, DataCellGenerator<DataObject>>
_createColumnGenerators<DataObject extends Object>(
  BuildContext context,
  ObjectChangeHandler<DataObject>? onObjectValueChanged,
  bool Function(String)? propertyFilter,
) {
  if (!reflectableMarker.canReflectType(DataObject)) {
    _logger.warning(
      "Cannot generate table view for type '$DataObject' since it's not reflectable.",
    );
    return <String, DataCellGenerator<DataObject>>{};
  }

  Map<String, DataCellGenerator<DataObject>> columnInfos = {};

  var classMirror = reflectableMarker.reflectType(DataObject) as ClassMirror;
  Map<String, DeclarationMirror> classDeclarations = classMirror.declarations;

  classDeclarations.forEach((propertyName, declarationMirror) {
    if (declarationMirror is! VariableMirror) {
      return;
    }

    if ((propertyFilter != null) && !propertyFilter(propertyName)) {
      return;
    }

    switch (declarationMirror.type.reflectedType) {
      case String:
        columnInfos[propertyName] =
            _createDataCellGeneratorForColumn<DataObject, StringVariant>(
              context,
              declarationMirror,
              onObjectValueChanged,
            );
        break;
      case bool:
        columnInfos[propertyName] =
            _createDataCellGeneratorForColumn<DataObject, BoolVariant>(
              context,
              declarationMirror,
              onObjectValueChanged,
            );
        break;
      case int:
        columnInfos[propertyName] =
            _createDataCellGeneratorForColumn<DataObject, IntVariant>(
              context,
              declarationMirror,
              onObjectValueChanged,
            );
        break;
      default:
        columnInfos[propertyName] =
            _createDataCellGeneratorForColumn<DataObject, UnsupportedVariant>(
              context,
              declarationMirror,
              onObjectValueChanged,
            );
        break;
    }
  });
  return columnInfos;
}

class TableViewCell<CellType extends SupportedType> extends StatefulWidget {
  final ValueNotifier<CellType?> cellValueState;

  const TableViewCell({super.key, required this.cellValueState});

  @override
  TableViewCellState<CellType> createState() => TableViewCellState<CellType>();
}

class TableViewCellState<CellType extends SupportedType>
    extends State<TableViewCell<CellType>> {
  dynamic cellValue;

  void updateCellValue() {
    setState(() => cellValue = widget.cellValueState.value?.value);
  }

  void observeWidget(
    covariant TableViewCell<CellType>? oldWidget,
    covariant TableViewCell<CellType> newWidget,
  ) {
    if (oldWidget != null) {
      oldWidget.cellValueState.removeListener(updateCellValue);
    }

    newWidget.cellValueState.addListener(updateCellValue);
    updateCellValue();
  }

  @override
  void initState() {
    super.initState();
    observeWidget(null, widget);
  }

  @override
  void didUpdateWidget(covariant TableViewCell<CellType> oldWidget) {
    super.didUpdateWidget(oldWidget);
    observeWidget(oldWidget, widget);
  }

  @override
  Widget build(BuildContext context) {
    if (cellValue == null) {
      return const Text("null");
    }

    return Text(cellValue.toString());
  }
}

abstract class TableViewCellPopup<CellType extends SupportedType>
    extends WatchingWidget {
  final CellType? initialValue;
  final currentValue = ValueNotifier<CellType?>(null);
  final bool isNullable;
  final CellValueHandler<CellType?> onCellValueSubmitted;

  TableViewCellPopup({
    super.key,
    required this.initialValue,
    required this.isNullable,
    required this.onCellValueSubmitted,
  }) {
    currentValue.value = initialValue;
  }

  void back(BuildContext context) {
    Navigator.pop(context);
  }

  void submitInternalValue(BuildContext context) {
    if (initialValue != currentValue.value) {
      onCellValueSubmitted(currentValue.value);
    }
    back(context);
  }

  void setInternalNullState(bool? isNullChecked) {
    CellType? newValue;
    if (isNullChecked == null || isNullChecked) {
      newValue = createDefaultValue<CellType>();
    } else {
      newValue = null;
    }
    currentValue.value = newValue;
  }

  @override
  Widget build(BuildContext context) {
    final Widget actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ElevatedButton(
          onPressed: () => submitInternalValue(context),
          child: Text(MaterialLocalizations.of(context).saveButtonLabel),
        ),
        CloseButton(
          onPressed: () {
            currentValue.value = initialValue;
            back(context);
          },
        ),
      ],
    );

    Widget createPopupContent(Widget content) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [content, actions],
      );
    }

    // WARN Non-null popup content must only be created if value is not null
    Widget createNonNullPopupContent() =>
        Padding(padding: const EdgeInsets.all(10), child: buildPopup(context));

    final valueIsNotNull = currentValue.map((value) => value != null);

    if (isNullable) {
      return StatefulBuilder(
        builder:
            (BuildContext context, void Function(void Function()) setState) {
              return Row(
                children: [
                  Checkbox(
                    value: valueIsNotNull.value,
                    onChanged: (newValue) =>
                        setState(() => setInternalNullState(newValue)),
                    tristate: false,
                  ),
                  Expanded(
                    child: createPopupContent(
                      valueIsNotNull.value
                          ? createNonNullPopupContent()
                          : Text(
                              Localizer.instance.text(
                                (l) => l.unexpectedNullValue,
                              ),
                            ),
                    ),
                  ),
                ],
              );
            },
      );
    }

    return createPopupContent(createNonNullPopupContent());
  }

  Widget buildPopup(BuildContext context) {
    return const Placeholder();
  }
}

class TableViewUnsupportedCellPopup
    extends TableViewCellPopup<UnsupportedVariant> {
  TableViewUnsupportedCellPopup({
    super.key,
    required super.initialValue,
    required super.isNullable,
    required super.onCellValueSubmitted,
  });

  @override
  Widget buildPopup(BuildContext context) {
    return Text(currentValue.value.toString());
  }
}

class TableViewIntCellPopup extends TableViewCellPopup<IntVariant> {
  TableViewIntCellPopup({
    super.key,
    required super.initialValue,
    required super.isNullable,
    required super.onCellValueSubmitted,
  });

  @override
  Widget buildPopup(BuildContext context) {
    return TextFormField(
      keyboardType: const TextInputType.numberWithOptions(
        decimal: false,
        signed: false,
      ),
      initialValue: currentValue.value?.value.toString(),
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (newValue) =>
          currentValue.value = IntVariant(int.parse(newValue)),
      onFieldSubmitted: (newValue) => submitInternalValue(context),
    );
  }
}

class TableViewStringCellPopup extends TableViewCellPopup<StringVariant> {
  TableViewStringCellPopup({
    super.key,
    required super.initialValue,
    required super.isNullable,
    required super.onCellValueSubmitted,
  });

  @override
  Widget buildPopup(BuildContext context) {
    return TextFormField(
      initialValue: currentValue.value?.value,
      onChanged: (newValue) => currentValue.value = StringVariant(newValue),
      onFieldSubmitted: (newValue) => submitInternalValue(context),
    );
  }
}

class TableViewBoolCellPopup extends TableViewCellPopup<BoolVariant> {
  TableViewBoolCellPopup({
    super.key,
    required super.initialValue,
    required super.isNullable,
    required super.onCellValueSubmitted,
  });

  @override
  Widget buildPopup(BuildContext context) {
    return StatefulBuilder(
      builder: (BuildContext context, void Function(void Function()) setState) {
        return Checkbox(
          value: currentValue.value?.value,
          onChanged: (newValue) {
            setState(() {
              currentValue.value = BoolVariant(newValue == true);
            });
          },
        );
      },
    );
  }
}

double _measureTextWidth(BuildContext context, String value, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: value, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.width;
}

Map<String, double> _calculateColumnWidths<DataObject extends Object>(
  BuildContext context,
  TableViewSource<DataObject> tableViewSource,
) {
  final theme = Theme.of(context);
  final dataTableTheme = DataTableTheme.of(context);
  final dataTextStyle =
      dataTableTheme.dataTextStyle ??
      theme.dataTableTheme.dataTextStyle ??
      theme.textTheme.bodyMedium;
  final headingTextStyle =
      theme.dataTableTheme.headingTextStyle ?? theme.textTheme.titleSmall;
  final horizontalMargin = theme.dataTableTheme.horizontalMargin ?? 24.0;
  final columnSpacing = theme.dataTableTheme.columnSpacing ?? 56.0;
  final hasCheckboxColumn =
      tableViewSource._onSelectedChanged != null &&
      tableViewSource.content.isNotEmpty;
  final columnNames = tableViewSource._generators.keys.toList();

  return {
    for (var index = 0; index < columnNames.length; index++)
      columnNames[index]: _calculateColumnWidth(
        context,
        tableViewSource,
        columnNames[index],
        index,
        columnNames.length,
        headingTextStyle,
        dataTextStyle,
        horizontalMargin,
        columnSpacing,
        hasCheckboxColumn,
      ),
  };
}

double _calculateColumnWidth<DataObject extends Object>(
  BuildContext context,
  TableViewSource<DataObject> tableViewSource,
  String columnName,
  int columnIndex,
  int columnCount,
  TextStyle? headingTextStyle,
  TextStyle? dataTextStyle,
  double horizontalMargin,
  double columnSpacing,
  bool hasCheckboxColumn,
) {
  var width = _measureTextWidth(context, columnName, headingTextStyle);
  for (final entry in tableViewSource.content) {
    final value = reflectableMarker
        .reflect(entry.value)
        .invokeGetter(columnName);
    width = math.max(
      width,
      _measureTextWidth(context, value?.toString() ?? "null", dataTextStyle),
    );
  }
  final startPadding = columnIndex == 0
      ? (hasCheckboxColumn ? horizontalMargin / 2 : horizontalMargin)
      : columnSpacing / 2;
  final endPadding = columnIndex == columnCount - 1
      ? horizontalMargin
      : columnSpacing / 2;
  return width + startPadding + endPadding;
}

double _calculateTableMinWidth(Iterable<double> columnWidths) =>
    columnWidths.fold<double>(96, (width, columnWidth) => width + columnWidth);

class TableView<DataObject extends Object> extends StatelessWidget {
  final TableViewSource<DataObject> tableViewSource;

  const TableView({super.key, required this.tableViewSource});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: tableViewSource,
      builder: (context, _) {
        if (tableViewSource._generators.isEmpty) {
          return Text(Localizer.instance.text((l) => l.noDataAvailable));
        }

        final columnWidths = _calculateColumnWidths(context, tableViewSource);

        final List<DataColumn> dataColumns = columnWidths.entries
            .toList()
            .asMap()
            .entries
            .map(
              (column) => DataColumn2(
                label: Text(column.value.key),
                minWidth: column.value.value,
                onSort: (_, ascending) =>
                    tableViewSource.sort(column.key, ascending),
              ),
            )
            .toList();
        final minWidth = _calculateTableMinWidth(columnWidths.values);

        return PaginatedDataTable2(
          columns: dataColumns,
          source: tableViewSource,
          sortColumnIndex: tableViewSource._sortColumnIndex,
          sortAscending: tableViewSource._sortAscending,
          rowsPerPage: 20,
          showFirstLastButtons: true,
          /* NOTE 2025-12-22: Even if true checkboxes are only visible if data
           * rows have onSelectChanged set
           */
          showCheckboxColumn: true,
          minWidth: minWidth,
        );
      },
    );
  }
}

class TableViewSourceEntry<DataObject extends Object> {
  DataObject value;
  bool selected;

  TableViewSourceEntry({required this.value, required this.selected});
}

class TableViewSource<DataObject extends Object> extends DataTableSource {
  final content = ListNotifier<TableViewSourceEntry<DataObject>>(data: []);
  final Map<String, DataCellGenerator<DataObject>> _generators = {};
  void Function(DataObject, bool)? _onSelectedChanged;
  bool _isInitialized = false;
  String? _sortColumnName;
  bool _sortAscending = true;
  bool _isSortingContent = false;

  TableViewSource();

  int? get _sortColumnIndex {
    final columnName = _sortColumnName;
    return columnName == null
        ? null
        : _generators.keys.toList().indexOf(columnName);
  }

  void initialize({
    required BuildContext context,
    ObjectChangeHandler<DataObject>? onCellChanged,
    void Function(DataObject, bool)? onSelectedChanged,
    bool Function(String)? propertyFilter,
  }) {
    _onSelectedChanged = onSelectedChanged;

    if (_isInitialized) {
      _generators.clear();
    }

    _generators.addAll(
      _createColumnGenerators<DataObject>(
        context,
        onCellChanged,
        propertyFilter,
      ),
    );
    if (_sortColumnName != null && !_generators.containsKey(_sortColumnName)) {
      _sortColumnName = null;
    }
    if (_sortColumnName == null && _generators.isNotEmpty) {
      _sortColumnName = _generators.keys.first;
      _sortAscending = true;
    }

    if (!_isInitialized) {
      content.addListener(_handleContentChanged);

      _isInitialized = true;
    }

    _sortContent();
  }

  void sort(int columnIndex, bool ascending) {
    if (_isSortingContent) {
      return;
    }

    final columnName = _generators.keys.elementAt(columnIndex);
    _sortColumnName = columnName;
    _sortAscending = ascending;

    if (_sortContent()) {
      notifyListeners();
    }
  }

  void _handleContentChanged() {
    if (_isSortingContent) {
      return;
    }

    _sortContent();
    notifyListeners();
  }

  bool _sortContent() {
    if (_isSortingContent) {
      return false;
    }

    final columnName = _sortColumnName;
    if (columnName == null) {
      return false;
    }

    _isSortingContent = true;
    try {
      content.sort((first, second) {
        final firstValue = reflectableMarker
            .reflect(first.value)
            .invokeGetter(columnName);
        final secondValue = reflectableMarker
            .reflect(second.value)
            .invokeGetter(columnName);
        final comparison = _compareSortValues(firstValue, secondValue);
        return _sortAscending ? comparison : -comparison;
      });
    } finally {
      _isSortingContent = false;
    }
    return true;
  }

  @override
  DataRow? getRow(int rowIndex) {
    assert(_isInitialized, "Do not use table source before initializing it");

    if ((rowIndex > content.length) || (rowIndex < 0)) {
      return null;
    }

    final TableViewSourceEntry<DataObject> entry = content[rowIndex];
    final DataObject object = entry.value;
    final List<DataCell> cells = [];

    for (final generator in _generators.values) {
      cells.add(generator(object));
    }

    return DataRow(
      cells: cells,
      selected: entry.selected,
      onSelectChanged: (_onSelectedChanged == null)
          ? null
          : (bool? selected) {
              /* NOTE 2025-23-22: The selection state may be null at least
               * in situations where the row is disabled
               */
              final bool isActuallySelected = selected == true;
              entry.selected = isActuallySelected;
              _onSelectedChanged!.call(entry.value, isActuallySelected);
              content.notifyListeners();
            },
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => content.length;

  @override
  int get selectedRowCount =>
      content.where((entry) => entry.selected == true).length;
}

int _compareSortValues(Object? first, Object? second) {
  if (first == null) {
    return second == null ? 0 : -1;
  }
  if (second == null) {
    return 1;
  }
  if (first is int && second is int) {
    return first.compareTo(second);
  }
  if (first is String && second is String) {
    return first.compareTo(second);
  }
  if (first is bool && second is bool) {
    if (first == second) {
      return 0;
    }
    return first ? 1 : -1;
  }
  return first.toString().compareTo(second.toString());
}
