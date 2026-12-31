use std::env::current_dir;

use backend_paths::paths::{canonicalize_path, get_user_data_dir};
pub use flexi_logger::LoggerHandle;
pub use flexi_logger::writers::LogWriter;
use flexi_logger::{
    AdaptiveFormat, Cleanup, Criterion, Duplicate, FileSpec, LogfileSelector, Logger, Naming,
    WriteMode, json_format,
};

static LOG_DIRECTORY_NAME: &str = "logs";

pub fn existing_log_paths(logger: &LoggerHandle, basename: &str) -> String {
    let paths = logger
        .existing_log_files(&LogfileSelector::default().with_r_current())
        .map(|paths| {
            paths
                .into_iter()
                .map(|path| path.to_string_lossy().into_owned())
                .collect::<Vec<_>>()
                .join("\0")
        })
        .unwrap_or_else(|error| {
            log::error!("Could not list logger files: {error}");
            String::new()
        });
    format!("{basename}\0{paths}")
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
