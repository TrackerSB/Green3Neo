import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:green3neo/localizer.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class CurrencyField extends StatelessWidget {
  final String name = "currency";

  const CurrencyField({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();

    return FormBuilderTextField(
      name: name,
      decoration: InputDecoration(
        labelText: Localizer.instance.text((l) => l.amount(unit: "€")),
        prefixText: "€",
        suffixText: "EUR",
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        CurrencyTextInputFormatter.currency(
          locale: locale,
          name: "EUR",
          symbol: "",
          decimalDigits: 2,
          enableNegative: false,
          maintainCursorPosition: true,
        ),
      ],
      validator: (value) {
        final amount = value == null || value.isEmpty
            ? null
            : NumberFormat.decimalPattern(locale).tryParse(value);
        if (amount == null || amount <= 0) {
          return Localizer.instance.text((l) => l.invalidAmount(unit: "€"));
        }
        return null;
      },
      valueTransformer: (String? value) {
        if (value == null || value.isEmpty) {
          return null;
        }
        return NumberFormat.decimalPattern(locale).parse(value).toDouble();
      },
    );
  }
}
