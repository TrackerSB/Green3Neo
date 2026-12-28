use sepa_types::{
    creditor_id::CreditorID, iban::IBAN, message_id::MessageID, name::Name, purpose::Purpose,
    validatable::Validatable,
};

pub(super) fn is_valid_message_id(value: &str) -> bool {
    MessageID {
        value: value.to_owned(),
    }
    .is_valid()
}

pub(super) fn is_valid_creditor_name(value: &str) -> bool {
    Name {
        value: value.to_owned(),
    }
    .is_valid()
}

pub(super) fn is_valid_iban(value: &str) -> bool {
    IBAN {
        value: value.to_owned(),
    }
    .is_valid()
}

pub(super) fn is_valid_creditor_id(value: &str) -> bool {
    CreditorID {
        value: value.to_owned(),
    }
    .is_valid()
}

pub(super) fn is_valid_purpose(value: &str) -> bool {
    Purpose {
        value: value.to_owned(),
    }
    .is_valid()
}
