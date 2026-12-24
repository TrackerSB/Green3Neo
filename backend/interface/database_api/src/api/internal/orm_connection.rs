use database_types::connection_description::DatabaseBackend;
#[cfg(feature = "mysql")]
use diesel::MysqlConnection;
#[cfg(feature = "postgres")]
use diesel::PgConnection;
use diesel::{MultiConnection, RunQueryDsl};
use sea_query::QueryStatementWriter;

use crate::api::models;
use log::error;
use super::sql_stringifier::SqlStringifier;

#[derive(MultiConnection)]
pub(super) enum OrmConnection {
    #[cfg(feature = "mysql")]
    MySql(MysqlConnection),
    #[cfg(feature = "postgres")]
    PostgreSql(PgConnection),
}

impl OrmConnection {
    pub(super) fn get_backend(&self) -> DatabaseBackend {
        match self {
            #[cfg(feature = "postgres")]
            Self::PostgreSql(_) => DatabaseBackend::PostgreSql,
            #[cfg(feature = "mysql")]
            Self::MySql(_) => DatabaseBackend::MySql,
        }
    }

    pub(super) fn load_member<QueryType>(&mut self, sql_query: QueryType) -> Option<Vec<models::Member>>
    where
        QueryType: QueryStatementWriter,
        DatabaseBackend: SqlStringifier<QueryType>,
    {
        let sql_query_string = self.get_backend().to_sql_string(sql_query);
        let query_result = diesel::sql_query(&sql_query_string).load::<models::Member>(self);

        query_result.map_err(|error| {
            error!("Executing query '{}' failed due '{}'", sql_query_string, error);
            error
        }).ok()
    }

    pub(super) fn execute_sql<QueryType>(&mut self, sql_query: QueryType) -> Option<usize>
    where
        DatabaseBackend: SqlStringifier<QueryType>,
    {
        let sql_query_string = self.get_backend().to_sql_string(sql_query);
        let query_result = diesel::sql_query(&sql_query_string).execute(self);

        query_result.map_err(|error| {
            error!("Executing query '{}' failed due '{}'", sql_query_string, error);
            error
        }).ok()
    }
}
