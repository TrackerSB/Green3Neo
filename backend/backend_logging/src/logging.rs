use std::env::current_dir;

use backend_paths::paths::{canonicalize_path, get_user_data_dir};
pub use flexi_logger::LoggerHandle;
pub use flexi_logger::writers::LogWriter;
use flexi_logger::{
    AdaptiveFormat, Cleanup, Criterion, Duplicate, FileSpec, LogfileSelector, Logger, Naming,
    WriteMode, json_format,
};

static LOG_DIRECTORY_NAME: &str = "logs";

pub fn existing_log_paths(logger: &LoggerHandle) -> Vec<String> {
    logger
        .existing_log_files(&LogfileSelector::default().with_r_current())
        .map(|paths| {
            paths
                .into_iter()
                .map(|path| path.to_string_lossy().into_owned())
                .collect::<Vec<_>>()
        })
        .unwrap_or_else(|error| {
            log::error!("Could not list logger files: {error}");
            Vec::new()
        })
}

pub fn create_logger(
    additional_writer: Option<Box<dyn LogWriter>>,
    basename: &str,
) -> LoggerHandle {
    let logger_creation_result = Logger::try_with_env_or_str("info");
    if logger_creation_result.is_err() {
        panic!(
            "Could not create logger due '{}'",
            logger_creation_result.err().unwrap()
        );
    }

    let mut logger = logger_creation_result.unwrap().format(json_format);

    let user_project_dir = get_user_data_dir();
    let log_directory_path = user_project_dir.join(LOG_DIRECTORY_NAME);
    let log_directory =
        canonicalize_path(log_directory_path).unwrap_or_else(|| current_dir().unwrap());

    let file_spec = FileSpec::default()
        .directory(&log_directory)
        .suppress_timestamp()
        .basename(basename);
    if additional_writer.is_some() {
        logger = logger.log_to_file_and_writer(file_spec, additional_writer.unwrap());
    } else {
        logger = logger.log_to_file(file_spec);
    }

    logger = logger
        .duplicate_to_stderr(Duplicate::Warn)
        .adaptive_format_for_stderr(AdaptiveFormat::Detailed)
        .write_mode(WriteMode::Async)
        .rotate(
            Criterion::Size(1024 * 1024 * 1024), // 1 GB
            Naming::Numbers,
            Cleanup::KeepLogFiles(1),
        );

    let logger_config_result = logger.start_with_specfile(log_directory.join("logspec.toml"));

    if logger_config_result.is_err() {
        panic!(
            "Could not configure logger in directory '{}' due '{}'",
            log_directory.display(),
            logger_config_result.err().unwrap()
        );
    }

    logger_config_result.unwrap()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{
        fs,
        path::PathBuf,
        time::{SystemTime, UNIX_EPOCH},
    };

    #[test]
    fn existing_log_paths_lists_the_active_log_file() {
        let unique_id = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .expect("system clock should be after the Unix epoch")
            .as_nanos();
        let log_directory = std::env::temp_dir().join(format!(
            "backend_logging_test_{}_{}",
            std::process::id(),
            unique_id
        ));
        fs::create_dir_all(&log_directory).expect("temporary log directory should be created");

        let logger = Logger::try_with_str("info")
            .expect("logger should be created")
            .log_to_file(
                FileSpec::default()
                    .directory(&log_directory)
                    .suppress_timestamp()
                    .basename("test"),
            )
            .start()
            .expect("file logger should start");

        log::info!("test log entry");
        logger.flush();

        let paths = existing_log_paths(&logger);
        assert_eq!(paths.len(), 1);
        assert_eq!(PathBuf::from(&paths[0]), log_directory.join("test_rCURRENT.log"));

        logger.shutdown();
        fs::remove_dir_all(log_directory).expect("temporary log directory should be removed");
    }
}
