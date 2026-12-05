pub fn transliterate(value: &str) -> String {
    sepa_types::transliteration::transliterate(value)
}

#[cfg(test)]
mod tests {
    use super::transliterate;

    #[test]
    fn transliterate_uses_the_sepa_type_transformation() {
        assert_eq!(transliterate("Café"), "Cafe");
    }
}
