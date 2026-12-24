// Profile persistence helpers.
mod profile;
mod system_profile;
mod user_profile;

use std::path::{Path, PathBuf};
use serde::{Serialize, de::DeserializeOwned};

// Profile file paths and generic serialization operations.
pub(super) fn system_profile_config_path() -> PathBuf {
    system_profile::get_config_path()
}

pub(super) fn user_profile_config_path() -> PathBuf {
    user_profile::get_config_path()
}

pub(super) fn load_profile_from_path<T: DeserializeOwned>(path: &Path, name: &str) -> Option<T> {
    profile::load_profile_from_path(path, name)
}

pub(super) fn save_profile_to_path<T: Serialize + std::fmt::Debug>(profile: T, path: &Path, name: &str) {
    profile::save_profile_to_path(profile, path, name);
}
