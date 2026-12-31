use backend_logging::logging::{LoggerHandle, create_logger, existing_log_paths};
use std::sync::LazyLock;

static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, "backend_api"));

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

pub fn log_file_paths() -> String {
    existing_log_paths(&LOGGER)
}
