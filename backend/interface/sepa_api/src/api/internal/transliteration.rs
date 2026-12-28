pub(super) fn transliterate(value: &str, locale: &str) -> Result<String, String> {
    sepa_types::transliteration::transliterate(value, locale)
}

#[cfg(test)]
mod tests {
    use super::transliterate;

    #[test]
    fn transliterate_uses_the_sepa_type_transformation() {
        assert_eq!(transliterate("Café", "en").unwrap(), "Cafe");
    }
}
