use std::sync::LazyLock;

use regex::Regex;

// EPC SDD Customer-to-PSP Implementation Guidelines 2025, section 1.4.
const SEPA_BASIC_LATIN_CHARACTERS: &str =
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/-?:().,'+ ";

static IBAN_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"\A[A-Z]{2}[0-9]{2}[A-Za-z0-9]{11,30}\z")
        .expect("IBAN validation regex must compile")
});
static CREDITOR_ID_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"\A[A-Z]{2}[0-9]{2}[A-Z0-9]{3}[A-Z0-9]{1,28}\z")
        .expect("SEPA creditor ID validation regex must compile")
});
static MAX_35_TEXT_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?s)\A.{1,35}\z").expect("Max35Text validation regex must compile")
});
static MAX_140_TEXT_REGEX: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"(?s)\A.{1,140}\z").expect("Max140Text validation regex must compile")
});

fn is_valid_text(value: &str, regex: &Regex) -> bool {
    !value.trim().is_empty()
        && regex.is_match(value)
        && value
            .chars()
            .all(|character| SEPA_BASIC_LATIN_CHARACTERS.contains(character))
}

fn has_valid_reference_slashes(value: &str) -> bool {
    !value.starts_with('/') && !value.ends_with('/') && !value.contains("//")
}

fn has_valid_mod97_checksum(value: &str) -> bool {
    let mut remainder = 0u32;
    let rotated_value: String = value[4..].chars().chain(value[..4].chars()).collect();

    for character in rotated_value.chars() {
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

pub fn is_valid_message_id(value: &str) -> bool {
    is_valid_text(value, &MAX_35_TEXT_REGEX) && has_valid_reference_slashes(value)
}

pub fn is_valid_creditor_name(value: &str) -> bool {
    is_valid_text(value, &MAX_140_TEXT_REGEX)
}

pub fn is_valid_iban(value: &str) -> bool {
    IBAN_REGEX.is_match(value) && has_valid_mod97_checksum(value)
}

pub fn is_valid_creditor_id(value: &str) -> bool {
    CREDITOR_ID_REGEX.is_match(value) && has_valid_mod97_checksum(value)
}

pub fn is_valid_purpose(value: &str) -> bool {
    is_valid_text(value, &MAX_140_TEXT_REGEX)
}

#[cfg(test)]
mod tests {
    use super::{
        is_valid_creditor_id, is_valid_creditor_name, is_valid_iban, is_valid_message_id,
        is_valid_purpose,
    };

    #[test]
    fn message_id_must_be_nonblank_and_at_most_35_characters() {
        assert!(is_valid_message_id("invoice-2026-001"));
        assert!(is_valid_message_id("A z0/-?:().,'+"));
        assert!(is_valid_message_id(&"x".repeat(35)));
        assert!(!is_valid_message_id(""));
        assert!(!is_valid_message_id("   "));
        assert!(!is_valid_message_id(&"x".repeat(36)));
        assert!(!is_valid_message_id("invo&ce"));
        assert!(!is_valid_message_id("demo_msg_id"));
        assert!(!is_valid_message_id("r\u{e9}ference"));
        assert!(!is_valid_message_id("/reference"));
        assert!(!is_valid_message_id("reference/"));
        assert!(!is_valid_message_id("ref//erence"));
    }

    #[test]
    fn creditor_name_must_be_nonblank_and_at_most_140_characters() {
        assert!(is_valid_creditor_name("Example Creditor"));
        assert!(is_valid_creditor_name("ACME /-?:().,'+ 123"));
        assert!(is_valid_creditor_name(&"x".repeat(140)));
        assert!(!is_valid_creditor_name(" \t "));
        assert!(!is_valid_creditor_name(&"x".repeat(141)));
        assert!(!is_valid_creditor_name("Muller & Sons"));
        assert!(!is_valid_creditor_name("M\u{fc}ller GmbH"));
    }

    #[test]
    fn iban_must_match_format_and_checksum() {
        assert!(is_valid_iban("DE89370400440532013000"));
        assert!(is_valid_iban("GB82WEST12345698765432"));
        assert!(is_valid_iban("GB82west12345698765432"));
        assert!(!is_valid_iban("DE08370400440532013000"));
        assert!(!is_valid_iban("de89370400440532013000"));
        assert!(!is_valid_iban("DE8937040044053201300"));
    }

    #[test]
    fn creditor_id_must_be_nonblank_and_at_most_35_characters() {
        assert!(is_valid_creditor_id("DE74ZZZ09999999999"));
        assert!(!is_valid_creditor_id("DE98ZZZ09999999999"));
        assert!(!is_valid_creditor_id("de74ZZZ09999999999"));
        assert!(!is_valid_creditor_id("DE74ZZZ"));
        let maximum_length_id = format!("DE12ZZZ{}", "1".repeat(28));
        assert!(is_valid_creditor_id(&maximum_length_id));
        assert!(!is_valid_creditor_id(&format!("DE12ZZZ{}", "1".repeat(29))));
    }

    #[test]
    fn purpose_must_be_nonblank_and_at_most_140_characters() {
        assert!(is_valid_purpose("Membership fee"));
        assert!(is_valid_purpose("/Membership fee/"));
        assert!(is_valid_purpose("Fee: March 2026 + VAT."));
        assert!(is_valid_purpose(&"x".repeat(140)));
        assert!(!is_valid_purpose("\n\t"));
        assert!(!is_valid_purpose(&"x".repeat(141)));
        assert!(!is_valid_purpose("Lunch €12"));
    }
}
