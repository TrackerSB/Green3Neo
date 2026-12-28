use std::path::PathBuf;

use backend_paths::paths::get_user_config_dir;
use config::{FileFormat, FileStoredFormat};

static CONFIG_FILE_STEM: &str = "system_profile";
static CONFIG_FILE_FORMAT: FileFormat = FileFormat::Toml;

pub(super) fn get_config_path() -> PathBuf {
    get_user_config_dir()
        .join(CONFIG_FILE_STEM)
        .with_extension(CONFIG_FILE_FORMAT.file_extensions()[0])
}
