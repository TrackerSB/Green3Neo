// Connection construction and backend adapters.
mod connection;
mod db_connection;
mod orm_connection;
mod sql_stringifier;
mod ssh_connection;

// Database schema and member operations.
pub(super) mod schema;
mod member;

// Test-only database setup.
#[cfg(test)]
mod test_database_common;

// Internal model conversion support.
#[flutter_rust_bridge::frb(ignore)]
pub(super) trait JsonFieldConversion {
    fn get_json_value_generator(field_name: &str) -> Box<dyn Fn(&str) -> serde_json::Value>;
}

use crate::api::models;
use database_types::connection_description::ConnectionDescription;

// API-facing member operations.
pub(super) async fn get_all_members(
    description: ConnectionDescription,
) -> Option<Vec<models::Member>> {
    member::get_all_members(description).await
}

pub(super) async fn change_member(
    description: ConnectionDescription,
    changes: Vec<(String, Option<String>)>,
) -> usize {
    member::change_member(description, changes).await
}
