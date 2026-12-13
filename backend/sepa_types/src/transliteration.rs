pub fn transliterate(value: &str, locale: &str) -> Result<String, String> {
    let transliterator =
        text_transliterate::Transliterator::new(locale).map_err(|error| error.to_string())?;
    let mut output = String::new();
    let mut remaining = value;

    loop {
        match transliterator.try_transliterate(remaining) {
            Ok(transliterated) => {
                output.push_str(&transliterated);
                return Ok(output);
            }
            Err(unmapped) => {
                let (supported, unsupported_and_rest) = remaining.split_at(unmapped.byte_offset);
                output.push_str(&transliterator.transliterate(supported));
                output.push('_');
                remaining = &unsupported_and_rest[unmapped.character.len_utf8()..];
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::transliterate;

    #[test]
    fn transliterates_accented_text_without_changing_ascii_punctuation() {
        assert_eq!(transliterate("Café & Crème", "en").unwrap(), "Cafe & Creme");
    }

    #[test]
    fn transliterates_umlauts_using_the_ui_locale() {
        assert_eq!(transliterate("äöü", "de").unwrap(), "aeoeue");
        assert_eq!(transliterate("äöü", "en").unwrap(), "aou");
    }

    #[test]
    fn replaces_unsupported_characters_with_underscores() {
        assert_eq!(
            transliterate("before\u{10FFFF}after", "en").unwrap(),
            "before_after"
        );
        assert_eq!(transliterate("a?b", "en").unwrap(), "a?b");
    }

    #[test]
    fn leaves_ascii_text_unchanged() {
        assert_eq!(
            transliterate("Membership fee: 2026", "en").unwrap(),
            "Membership fee: 2026"
        );
    }

    #[test]
    fn rejects_unknown_locales() {
        assert!(transliterate("text", "not-a-locale").is_err());
    }
}
