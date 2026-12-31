use backend_logging::logging::{LoggerHandle, create_logger, existing_log_paths};
use std::sync::LazyLock;

static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, "sepa_api"));

pub(super) fn init_logging() {
    LOGGER.flush();
    log::info!("SEPA API loaded");
}

pub fn log_file_paths() -> String {
    existing_log_paths(&LOGGER)
}
