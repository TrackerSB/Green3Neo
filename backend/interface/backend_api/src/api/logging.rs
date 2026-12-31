use backend_logging::logging::{LoggerHandle, create_logger, existing_log_paths};
use std::sync::LazyLock;

const LOG_FILE_BASENAME: &str = "backend_api";
static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, LOG_FILE_BASENAME));

pub(super) fn init_logging() {
    LOGGER.flush();
    log::info!("Backend API loaded");
}

pub fn flush_logs() {
    LOGGER.flush();
}

pub fn info(message: String) {
    log::info!("{}", message);
}

pub fn warn(message: String) {
    log::warn!("{}", message);
}

pub fn error(message: String) {
    log::error!("{}", message);
}

pub fn log_file_paths() -> (String, Vec<String>) {
    (LOG_FILE_BASENAME.to_string(), existing_log_paths(&LOGGER))
}
