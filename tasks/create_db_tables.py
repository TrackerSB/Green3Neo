from pathlib import Path
from task_lib import db_connection
import sys


MEMBER_TABLE_SCHEMA = Path(__file__).resolve().parent / "resources/member_table.sql"


def _create_tables(connection: db_connection.DbConnection) -> None:
    db_connection.execute_query(connection, MEMBER_TABLE_SCHEMA.read_text())


def _main() -> None:
    connection = db_connection.create_connection()

    try:
        _create_tables(connection)
    except Exception as ex:
        print(f"Creation of database tables failed: {ex}")
        sys.exit(1)
    finally:
        connection.close()


if __name__ == "__main__":
    _main()
