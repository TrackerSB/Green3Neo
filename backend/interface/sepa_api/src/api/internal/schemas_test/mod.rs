#[cfg(test)]
mod test {
    use backend_testing::testing;
    use chrono::{NaiveDate, NaiveDateTime};
    use log::info;
    use sepa_types::creditor::Creditor;
    use sepa_types::creditor_id::CreditorID;
    use sepa_types::debitor::Debitor;
    use sepa_types::iban::IBAN;
    use sepa_types::mandate::Mandate;
    use sepa_types::mandate_id::MandateID;
    use sepa_types::message_id::MessageID;
    use sepa_types::name::Name;
    use sepa_types::purpose::Purpose;
    use sepa_types::transaction::Transaction;

    use super::super::generation::generate_sepa_document;

    fn valid_inputs() -> (MessageID, NaiveDateTime, Creditor, Vec<Transaction>) {
        let message_id = MessageID {
            value: String::from("demo-msg-id"),
        };
        let collection_date = NaiveDate::from_ymd_opt(2026, 3, 15)
            .unwrap()
            .and_hms_opt(0, 0, 0)
            .unwrap();
        let creditor = Creditor {
            id: CreditorID {
                value: String::from("DE98ZZZ09999999999"),
            },
            name: Name {
                value: String::from("Gary Gathering"),
            },
            iban: IBAN {
                value: String::from("DE89370400440532013000"),
            },
        };
        let transactions = vec![Transaction {
            debitor: Debitor {
                name: Name {
                    value: String::from("Paying, Paula"),
                },
                iban: IBAN {
                    value: String::from("DE89370400440532013000"),
                },
                mandate: Mandate {
                    id: MandateID {
                        value: String::from("fancyMandateID"),
                    },
                    date_of_signature_utc: NaiveDate::from_ymd_opt(2024, 12, 12)
                        .unwrap()
                        .and_hms_opt(0, 0, 0)
                        .unwrap(),
                },
            },
            value: 42f64,
            purpose: Purpose {
                value: String::from("Some unknown reason for collecting money"),
            },
        }];

        (message_id, collection_date, creditor, transactions)
    }

    fn setup_test() {
        testing::setup_test();
    }

    fn tear_down(expected_num_severe_messages: usize) {
        testing::tear_down(expected_num_severe_messages);
    }

    #[test]
    fn test_generate_sepa_xml() {
        setup_test();

        let (message_id, collection_date, creditor, transactions) = valid_inputs();

        let error = generate_sepa_document(
            MessageID {
                value: String::new(),
            },
            collection_date,
            creditor.clone(),
            vec![],
        )
        .unwrap_err();
        assert_eq!(
            error.kind(),
            std::io::ErrorKind::InvalidInput,
            "expected invalid message ID to return InvalidInput"
        );

        let xml_content =
            generate_sepa_document(message_id, collection_date, creditor, transactions).unwrap();

        info!("{}", xml_content);

        // FIXME Validate XML against XSD

        tear_down(0);
    }

    #[test]
    fn test_generate_sepa_document_rejects_invalid_fields() {
        let (message_id, date, mut creditor, transactions) = valid_inputs();
        creditor.name.value = String::from("Gary & Gathering");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, mut creditor, transactions) = valid_inputs();
        creditor.iban.value = String::from("DE08370400440532013000");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, mut creditor, transactions) = valid_inputs();
        creditor.id.value = String::from("DE74ZZZ09999999999");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, creditor, mut transactions) = valid_inputs();
        transactions[0].debitor.mandate.id.value = String::from("/invalid");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, creditor, mut transactions) = valid_inputs();
        transactions[0].debitor.iban.value = String::from("DE08370400440532013000");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, creditor, mut transactions) = valid_inputs();
        transactions[0].purpose.value = String::from("Lunch €12");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );

        let (message_id, date, creditor, mut transactions) = valid_inputs();
        transactions[0].debitor.name.value = String::from("Päula");
        assert_eq!(
            generate_sepa_document(message_id, date, creditor, transactions)
                .unwrap_err()
                .kind(),
            std::io::ErrorKind::InvalidInput
        );
    }
}
