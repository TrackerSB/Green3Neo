use std::{fs, path::Path};

use log::warn;
use serde::{Serialize, de::DeserializeOwned};

pub(super) fn load_profile_from_path<T: DeserializeOwned>(
    config_save_path: &Path,
    profile_name: &str,
) -> Option<T> {
    let serialized_profile = match fs::read_to_string(config_save_path) {
        Ok(profile) => profile,
        Err(error) => {
            warn!("Could not read '{}' due to '{}'", config_save_path.display(), error);
            return None;
        }
    };
    match toml::from_str(&serialized_profile) {
        Ok(profile) => Some(profile),
        Err(error) => {
            warn!("Could not deserialize {} from string '{}' due to '{}'", profile_name, serialized_profile, error);
            None
        }
    }
}

pub(super) fn save_profile_to_path<T: Serialize + std::fmt::Debug>(
    profile: T,
    config_save_path: &Path,
    profile_name: &str,
) {
    let serialized_profile = match toml::to_string_pretty(&profile) {
        Ok(serialized) => serialized,
        Err(error) => {
            warn!("Could not serialize {} '{:?}' due to '{}'", profile_name, profile, error);
            return;
        }
    };
    if let Err(error) = fs::write(config_save_path, serialized_profile) {
        warn!("Could not write serialized {} to file '{}' due to '{}'", profile_name, config_save_path.display(), error);
    }
}
