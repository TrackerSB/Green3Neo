use backend_logging::logging::{LoggerHandle, create_logger, existing_log_paths};
use std::sync::LazyLock;

const LOG_FILE_BASENAME: &str = "database_api";
static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, LOG_FILE_BASENAME));

pub(super) fn init_logging() {
    LOGGER.flush();
    log::info!("Database API loaded");
}

pub fn log_file_paths() -> (String, Vec<String>) {
    (LOG_FILE_BASENAME.to_string(), existing_log_paths(&LOGGER))
}
