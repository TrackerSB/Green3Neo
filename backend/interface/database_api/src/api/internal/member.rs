use crate::api::models;
use database_types::connection_description::ConnectionDescription;
use log::{error, info};
use sea_query::{Asterisk, Expr, Query};

use super::connection::get_connection;

pub(super) async fn get_all_members(
    description: ConnectionDescription,
) -> Option<Vec<models::Member>> {
    let mut connection = get_connection(description).await?;
    let query = Query::select().column(Asterisk).from("member").to_owned();
    connection.load_member(query).await
}

pub(super) async fn change_member(
    description: ConnectionDescription,
    changes: Vec<(String, Option<String>)>,
) -> usize {
    let Some(mut connection) = get_connection(description).await else {
        error!("Could not establish connection");
        return 0;
    };

    info!("Changing {} members...", changes.len());
    let change_entries = changes
        .into_iter()
        .map(|(column, new_value)| (column, new_value.map_or(Expr::null(), Expr::value)))
        .collect::<Vec<_>>();
    let update_statement = Query::update()
        .table("member")
        .values(change_entries)
        .to_owned();

    connection.execute_sql(update_statement).await.unwrap_or_else(|| {
        error!("Updating member failed");
        0
    })
}

#[cfg(test)]
mod test {
    use super::*;
    use super::super::db_connection::DbConnection;
    use super::super::test_database_common::{self, GetCurrentDBName};
    #[cfg(feature = "mysql")]
    use sqlx::MySqlPool;
    #[cfg(feature = "postgres")]
    use sqlx::PgPool;
    use sqlx::{Database, Pool};

    async fn setup_test<DB>(sqlx_pool: Pool<DB>) -> DbConnection
    where
        DB: Database + GetCurrentDBName,
    {
        test_database_common::setup_test(sqlx_pool).await
    }

    async fn test_get_all(mut connection: DbConnection) -> sqlx::Result<()> {
        let query = Query::select().column(Asterisk).from("member").to_owned();
        assert!(connection.load_member(query).await.is_some());
        test_database_common::tear_down(0);
        Ok(())
    }

    #[cfg(feature = "postgres")]
    #[sqlx::test(fixtures("../../../../../../tasks/resources/member_table.sql"))]
    async fn test_get_all_pg(pool: PgPool) -> sqlx::Result<()> {
        test_get_all(setup_test(pool).await).await
    }

    #[cfg(feature = "mysql")]
    #[sqlx::test(fixtures("../../../../../../tasks/resources/member_table.sql"))]
    async fn test_get_all_mysql(pool: MySqlPool) -> sqlx::Result<()> {
        test_get_all(setup_test(pool).await).await
    }
}

