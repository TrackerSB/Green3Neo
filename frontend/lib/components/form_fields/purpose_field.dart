import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:green3neo/interface/sepa_api/api/transliteration.dart';
import 'package:green3neo/interface/sepa_api/api/validation.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

class PurposeField extends AsyncValidatedTextField {
  PurposeField({super.key})
    : super(
        name: "purpose",
        decoration: InputDecoration(
          labelText: Localizer.instance.text((l) => l.purpose),
        ),
        validator: (value) => isValidPurpose(value: value),
        inputTransformer: (value, locale) =>
            transliterate(value: value, locale: locale),
        invalidMessage: () => Localizer.instance.text((l) => l.invalidPurpose),
        valueTransformer: (String? value) {
          return (value == null) ? null : Purpose(value: value);
        },
      );
}
