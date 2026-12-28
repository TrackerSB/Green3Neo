use crate::api::internal;
use crate::api::models;
use database_types::connection_description::ConnectionDescription;
use tokio::runtime::Runtime;

pub fn get_all_members(connection: ConnectionDescription) -> Option<Vec<models::Member>> {
    Runtime::new()
        .unwrap()
        .block_on(internal::get_all_members(connection))
}

pub struct ChangeRecord {
    // Primary key for identification
    pub membershipid: i32,

    // Data to change
    pub column: String,
    // FIXME How to transport type information for value or even derive it from column?
    pub previous_value: Option<String>,
    pub new_value: Option<String>,
}

pub fn change_member(connection: ConnectionDescription, changes: Vec<ChangeRecord>) -> usize {
    let changes = changes
        .into_iter()
        .map(|change| (change.column, change.new_value))
        .collect();
    Runtime::new()
        .unwrap()
        .block_on(internal::change_member(connection, changes))
}

