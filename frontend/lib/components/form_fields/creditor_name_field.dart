import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:green3neo/interface/sepa_api/api/transliteration.dart';
import 'package:green3neo/interface/sepa_api/api/validation.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

class CreditorNameField extends AsyncValidatedTextField {
  CreditorNameField({super.key})
    : super(
        name: "creditorName",
        decoration: InputDecoration(
          labelText: Localizer.instance.text((l) => l.creditorName),
        ),
        validator: (value) => isValidCreditorName(value: value),
        inputTransformer: (value, locale) =>
            transliterate(value: value, locale: locale),
        invalidMessage: () =>
            Localizer.instance.text((l) => l.invalidCreditorName),
        valueTransformer: (String? value) {
          return (value == null) ? null : Name(value: value);
        },
      );
}
