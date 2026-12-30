use backend_paths::paths::get_user_data_dir;
use std::fs;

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
    super::init::flush_logs();
    let log_directory = get_user_data_dir().join("logs");
    let Ok(entries) = fs::read_dir(log_directory) else {
        return String::new();
    };

    let mut paths: Vec<_> = entries
        .flatten()
        .filter_map(|entry| {
            let path = entry.path();
            let is_log_file = entry.file_type().is_ok_and(|kind| kind.is_file())
                && path.extension().is_some_and(|extension| extension == "log");
            is_log_file.then(|| path.to_string_lossy().into_owned())
        })
        .collect();

    paths.join("\0")
}
