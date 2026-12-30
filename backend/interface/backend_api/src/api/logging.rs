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

pub fn current_log_file_path() -> String {
    super::init::flush_logs();
    let log_directory = get_user_data_dir().join("logs");
    let Ok(entries) = fs::read_dir(log_directory) else {
        return String::new();
    };

    let Some(current_log) = entries
        .flatten()
        .filter(|entry| {
            let name = entry.file_name();
            let name = name.to_string_lossy();
            name.starts_with("backend_api") && name.ends_with(".log")
        })
        .max_by_key(|entry| entry.file_name())
    else {
        return String::new();
    };
    let path = current_log.path();

    path.to_string_lossy().into_owned()
}

pub fn read_file_contents(path: String) -> String {
    fs::read_to_string(path).unwrap_or_default()
}
