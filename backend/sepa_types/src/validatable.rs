use std::sync::LazyLock;

use regex::Regex;

use crate::{
    creditor_id::CreditorID, iban::IBAN, mandate_id::MandateID, message_id::MessageID, name::Name,
    purpose::Purpose,
};

// EPC SDD Core Customer-to-PSP Implementation Guidelines 2025 v1.0, §§1.4-1.5.3:
// https://www.europeanpaymentscouncil.eu/document-library/implementation-guidelines/sepa-direct-debit-core-customer-psp-implementation-1
const SEPA_BASIC_LATIN_CHARACTERS: &str =
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/-?:().,'+ ";

static IBAN_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    // Checks the generic IBAN pattern and length; country-specific formats are not checked.
    Regex::new(r"\A[A-Z]{2}[0-9]{2}[A-Za-z0-9]{11,30}\z")
        .expect("IBAN validation regex must compile")
});
// EPC §1.5.2 leaves the national identifier format country-specific; this checks its generic syntax.
static CREDITOR_ID_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"\A[A-Z]{2}[0-9]{2}[A-Z0-9]{3}[A-Za-z0-9/?:().,'+-]{1,28}\z")
        .expect("SEPA creditor ID validation regex must compile")
});
static MAX_35_TEXT_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?s)\A.{1,35}\z").expect("Max35Text validation regex must compile")
});
static MAX_140_TEXT_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?s)\A.{1,140}\z").expect("Max140Text validation regex must compile")
});

pub trait Validatable {
    fn is_valid(&self) -> bool;
}

impl Validatable for MessageID {
    fn is_valid(&self) -> bool {
        is_valid_identifier_text(&self.value, &MAX_35_TEXT_REGEX)
    }
}

impl Validatable for Name {
    fn is_valid(&self) -> bool {
        is_valid_text(&self.value, &MAX_140_TEXT_REGEX)
    }
}

impl Validatable for IBAN {
    fn is_valid(&self) -> bool {
        IBAN_REGEX.is_match(&self.value) && has_valid_mod97_checksum(&self.value)
    }
}

impl Validatable for CreditorID {
    fn is_valid(&self) -> bool {
        if !is_valid_text(&self.value, &MAX_35_TEXT_REGEX) {
            return false;
        }

        // EPC §1.5.2 makes creditor identifiers case- and space-insensitive.
        let normalized_value: String = self
            .value
            .chars()
            .filter(|character| *character != ' ')
            .map(|character| character.to_ascii_uppercase())
            .collect();

        CREDITOR_ID_REGEX.is_match(&normalized_value)
            && has_valid_identifier_slashes(&normalized_value)
            && has_valid_creditor_id_checksum(&normalized_value)
    }
}

impl Validatable for MandateID {
    fn is_valid(&self) -> bool {
        is_valid_identifier_text(&self.value, &MAX_35_TEXT_REGEX)
    }
}

impl Validatable for Purpose {
    fn is_valid(&self) -> bool {
        is_valid_text(&self.value, &MAX_140_TEXT_REGEX)
    }
}

fn is_valid_text(value: &str, regex: &Regex) -> bool {
    !value.trim().is_empty() && regex.is_match(value) && has_only_basic_latin_characters(value)
}

fn is_valid_identifier_text(value: &str, regex: &Regex) -> bool {
    is_valid_text(value, regex) && has_valid_identifier_slashes(value)
}

fn has_only_basic_latin_characters(value: &str) -> bool {
    value
        .chars()
        .all(|character| SEPA_BASIC_LATIN_CHARACTERS.contains(character))
}

fn has_valid_identifier_slashes(value: &str) -> bool {
    !value.starts_with('/') && !value.ends_with('/') && !value.contains("//")
}

fn has_valid_mod97_checksum(value: &str) -> bool {
    let rotated_value: String = value[4..].chars().chain(value[..4].chars()).collect();
    has_mod97_remainder_one(&rotated_value)
}

fn has_valid_creditor_id_checksum(value: &str) -> bool {
    // EPC §1.5.2 excludes positions 5-7 and strips non-alphanumerics from the national part.
    let check_input: String = value[7..]
        .chars()
        .filter(char::is_ascii_alphanumeric)
        .chain(value[..4].chars())
        .collect();
    has_mod97_remainder_one(&check_input)
}

fn has_mod97_remainder_one(value: &str) -> bool {
    let mut remainder = 0u32;
    for character in value.chars() {
        let character = character.to_ascii_uppercase();
        if character.is_ascii_digit() {
            remainder = (remainder * 10 + u32::from(character as u8 - b'0')) % 97;
        } else {
            let number = character as u8 - b'A' + 10;
            remainder = (remainder * 10 + u32::from(number / 10)) % 97;
            remainder = (remainder * 10 + u32::from(number % 10)) % 97;
        }
    }

    remainder == 1
}

#[cfg(test)]
mod tests {
    use super::Validatable;
    use crate::{
        creditor_id::CreditorID, iban::IBAN, mandate_id::MandateID, message_id::MessageID,
        name::Name, purpose::Purpose,
    };

    #[test]
    fn message_id_must_be_nonblank_and_at_most_35_characters() {
        assert!(
            MessageID {
                value: String::from("invoice-2026-001")
            }
            .is_valid()
        );
        assert!(
            MessageID {
                value: String::from("A z0/-?:().,'+")
            }
            .is_valid()
        );
        assert!(
            MessageID {
                value: "x".repeat(35)
            }
            .is_valid()
        );
        for value in [
            "",
            "   ",
            &"x".repeat(36),
            "invo&ce",
            "demo_msg_id",
            "r\u{e9}ference",
            "/reference",
            "reference/",
            "ref//erence",
        ] {
            assert!(
                !MessageID {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
    }

    #[test]
    fn creditor_name_must_be_nonblank_and_at_most_140_characters() {
        assert!(
            Name {
                value: String::from("Example Creditor")
            }
            .is_valid()
        );
        assert!(
            Name {
                value: String::from("ACME /-?:().,'+ 123")
            }
            .is_valid()
        );
        assert!(
            Name {
                value: "x".repeat(140)
            }
            .is_valid()
        );
        for value in [
            " \t ",
            &"x".repeat(141),
            "Muller & Sons",
            "M\u{fc}ller GmbH",
        ] {
            assert!(
                !Name {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
    }

    #[test]
    fn iban_must_match_format_and_checksum() {
        for value in [
            "DE89370400440532013000",
            "GB82WEST12345698765432",
            "GB82west12345698765432",
        ] {
            assert!(
                IBAN {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
        for value in [
            "DE08370400440532013000",
            "de89370400440532013000",
            "DE8937040044053201300",
        ] {
            assert!(
                !IBAN {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
    }

    #[test]
    fn creditor_id_must_follow_epc_format_and_checksum() {
        for value in [
            "DE98ZZZ09999999999",
            "DE98ABC09999999999",
            "de98zzz09999999999",
            "DE 98 ZZZ 09999999999",
        ] {
            assert!(
                CreditorID {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
        for value in [
            "DE74ZZZ09999999999",
            "DE98ZZZ",
            "DE98ZZZ09999999999/",
            "DE98ZZZ09999999999//x",
        ] {
            assert!(
                !CreditorID {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
        let maximum_length_id = format!("DE51ZZZ{}", "1".repeat(28));
        assert!(
            CreditorID {
                value: maximum_length_id
            }
            .is_valid()
        );
        assert!(
            !CreditorID {
                value: format!("DE51ZZZ{}", "1".repeat(29))
            }
            .is_valid()
        );
    }

    #[test]
    fn mandate_id_must_use_basic_latin_and_identifier_slash_rules() {
        for value in ["mandate-42", "A z0/-?:().,'+", &"x".repeat(35)] {
            assert!(
                MandateID {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
        for value in [
            "",
            "   ",
            &"x".repeat(36),
            "mandat\u{e9}",
            "/mandate",
            "mandate/",
            "man//date",
        ] {
            assert!(
                !MandateID {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
    }

    #[test]
    fn purpose_must_be_nonblank_and_at_most_140_characters() {
        for value in [
            "Membership fee",
            "/Membership fee/",
            "Fee: March 2026 + VAT.",
            &"x".repeat(140),
        ] {
            assert!(
                Purpose {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
        for value in ["\n\t", &"x".repeat(141), "Lunch €12"] {
            assert!(
                !Purpose {
                    value: value.to_owned()
                }
                .is_valid()
            );
        }
    }
}
