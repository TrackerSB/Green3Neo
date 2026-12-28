use chrono::NaiveDateTime;
use sepa_types::{creditor::Creditor, message_id::MessageID, transaction::Transaction};
use std::io::Error;

pub fn generate_sepa_document(
    message_id: MessageID,
    collection_date_utc: NaiveDateTime,
    creditor: Creditor,
    transactions: Vec<Transaction>,
) -> Result<String, Error> {
    super::internal::generate_sepa_document(
        message_id,
        collection_date_utc,
        creditor,
        transactions,
    )
}
