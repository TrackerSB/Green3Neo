import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:green3neo/interface/sepa_api/api/validation.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

class CreditorIbanField extends AsyncValidatedTextField {
  CreditorIbanField({super.key})
    : super(
        name: "creditorIban",
        decoration: InputDecoration(
          labelText: Localizer.instance.text((l) => l.creditorIban),
        ),
        validator: (value) => isValidIban(value: value),
        invalidMessage: () =>
            Localizer.instance.text((l) => l.invalidCreditorIban),
        valueTransformer: (String? value) {
          return (value == null) ? null : IBAN(value: value);
        },
      );
}
