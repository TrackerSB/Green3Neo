import 'package:green3neo/components/form_fields/async_validated_text_field.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:green3neo/interface/sepa_api/api/validation.dart';
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';

class CreditorIdField extends AsyncValidatedTextField {
  CreditorIdField({super.key})
    : super(
        name: "creditorId",
        decoration: InputDecoration(
          labelText: Localizer.instance.text((l) => l.creditorId),
        ),
        validator: (value) => isValidCreditorId(value: value),
        invalidMessage: () =>
            Localizer.instance.text((l) => l.invalidCreditorId),
        valueTransformer: (String? value) {
          return (value == null) ? null : CreditorID(value: value);
        },
      );
}
