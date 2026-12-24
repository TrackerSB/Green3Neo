pub fn info(message: String) {
    log::info!("{}", message);
}

pub fn warn(message: String) {
    log::warn!("{}", message);
}

pub fn error(message: String) {
    log::error!("{}", message);
}
