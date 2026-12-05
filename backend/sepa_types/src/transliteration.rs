pub fn transliterate(value: &str) -> String {
    deunicode::deunicode(value)
}

#[cfg(test)]
mod tests {
    use super::transliterate;

    #[test]
    fn transliterates_accented_text_without_changing_ascii_punctuation() {
        assert_eq!(transliterate("Café & Crème"), "Cafe & Creme");
    }

    #[test]
    fn leaves_ascii_text_unchanged() {
        assert_eq!(
            transliterate("Membership fee: 2026"),
            "Membership fee: 2026"
        );
    }
}
