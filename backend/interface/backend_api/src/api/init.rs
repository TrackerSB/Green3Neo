use backend_logging::logging::create_logger;
use flexi_logger::LoggerHandle;
use flutter_rust_bridge::frb;
use std::sync::LazyLock;

static LOGGER: LazyLock<LoggerHandle> = LazyLock::new(|| create_logger(None, "backend_api"));

#[frb(init)]
pub fn init_app() {
    flush_logs();
}

pub fn flush_logs() {
    LOGGER.flush();
}
