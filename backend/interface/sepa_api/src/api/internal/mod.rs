// Document generation.
mod generation;

// Generated SEPA schema types.
#[allow(clippy::all)]
mod schemas;

// Startup and utility modules.
mod init;
mod transliteration;
mod validation;

// Schema tests.
#[cfg(test)]
mod schemas_test;

use chrono::NaiveDateTime;
use sepa_types::{creditor::Creditor, message_id::MessageID, transaction::Transaction};
use std::io::Error;

// API-facing operation wrappers.
pub(super) fn generate_sepa_document(
    message_id: MessageID,
    collection_date_utc: NaiveDateTime,
    creditor: Creditor,
    transactions: Vec<Transaction>,
) -> Result<String, Error> {
    generation::generate_sepa_document(
        message_id,
        collection_date_utc,
        creditor,
        transactions,
    )
}

pub(super) fn init_app() {
    init::init_app();
}

pub(super) fn is_valid_message_id(value: &str) -> bool {
    validation::is_valid_message_id(value)
}

pub(super) fn is_valid_creditor_name(value: &str) -> bool {
    validation::is_valid_creditor_name(value)
}

pub(super) fn is_valid_iban(value: &str) -> bool {
    validation::is_valid_iban(value)
}

pub(super) fn is_valid_creditor_id(value: &str) -> bool {
    validation::is_valid_creditor_id(value)
}

pub(super) fn is_valid_purpose(value: &str) -> bool {
    validation::is_valid_purpose(value)
}

pub(super) fn transliterate(value: &str, locale: &str) -> Result<String, String> {
    transliteration::transliterate(value, locale)
}
