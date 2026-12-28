use std::sync::LazyLock;

use backend_logging::logging::create_logger;
use flexi_logger::LoggerHandle;

pub(super) fn init_app() {
    // FIXME Determine library name automatically
    static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, "sepa_api"));
    LOGGER.flush(); // Trigger creation of logger
}
