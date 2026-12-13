use std::{
    collections::HashSet,
    path::{Path, PathBuf},
};

use backend_paths::paths::get_user_config_dir;
use config::{FileFormat, FileStoredFormat};
use database_types::connection_description::ConnectionDescription;
use log::warn;
use sepa_types::creditor::Creditor;
use serde::{Deserialize, Serialize};

use crate::api::feature::Feature;
use crate::profile::{load_profile_from_path, normalize_features, save_profile_to_path};

#[derive(Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct UserProfile {
    pub creditor: Option<Creditor>,
    pub connection: Option<ConnectionDescription>,
    pub features: HashSet<Feature>,
}

static PROFILE_CONFIG_FILE_STEM: &str = "profile";
static PROFILE_CONFIG_FILE_FORMAT: FileFormat = FileFormat::Toml;

fn get_user_profile_config_path() -> PathBuf {
    get_user_config_dir()
        .join(PROFILE_CONFIG_FILE_STEM)
        .with_extension(PROFILE_CONFIG_FILE_FORMAT.file_extensions()[0])
}

pub(crate) fn load_user_profile() -> Option<UserProfile> {
    load_user_profile_from_path(&get_user_profile_config_path())
}

fn load_user_profile_from_path(config_save_path: &Path) -> Option<UserProfile> {
    let mut profile: UserProfile = load_profile_from_path(config_save_path, "profile")?;
    let added_features = normalize_features(&mut profile.features, &HashSet::new(), |feature| {
        !crate::api::feature::get_feature_description(feature.clone()).is_system_feature
    });
    if !added_features.is_empty() {
        warn!(
            "Added required profile features {:?} while loading profile",
            added_features
        );
    }

    Some(profile)
}

pub(crate) fn save_user_profile(profile: UserProfile) {
    save_user_profile_to_path(profile, &get_user_profile_config_path());
}

fn save_user_profile_to_path(profile: UserProfile, config_save_path: &Path) {
    save_profile_to_path(profile, config_save_path, "profile");
}

#[cfg(test)]
mod tests {
    use std::{
        collections::HashSet,
        fs,
        path::PathBuf,
        sync::atomic::{AtomicUsize, Ordering},
    };

    use super::{UserProfile, load_user_profile_from_path, save_user_profile_to_path};
    use crate::api::feature::Feature;

    struct TestProfilePath {
        path: PathBuf,
    }

    impl TestProfilePath {
        fn new() -> Self {
            static NEXT_ID: AtomicUsize = AtomicUsize::new(0);
            Self {
                path: std::env::temp_dir().join(format!(
                    "green3neo-profile-test-{}-{}.toml",
                    std::process::id(),
                    NEXT_ID.fetch_add(1, Ordering::Relaxed)
                )),
            }
        }
    }

    impl Drop for TestProfilePath {
        fn drop(&mut self) {
            if self.path.exists() {
                fs::remove_file(&self.path).expect("remove isolated profile test file");
            }
        }
    }

    #[test]
    fn saved_profile_can_be_loaded() {
        let test_file = TestProfilePath::new();
        let profile = UserProfile {
            features: HashSet::from([Feature::MemberView]),
            ..UserProfile::default()
        };

        save_user_profile_to_path(profile, &test_file.path);
        let loaded_profile =
            load_user_profile_from_path(&test_file.path).expect("load saved profile");

        assert!(loaded_profile.creditor.is_none());
        assert!(loaded_profile.connection.is_none());
        assert!(loaded_profile.features.contains(&Feature::MemberView));
    }

    #[test]
    fn loading_a_missing_profile_returns_none() {
        let test_file = TestProfilePath::new();

        assert!(load_user_profile_from_path(&test_file.path).is_none());
    }

    #[test]
    fn loading_malformed_toml_returns_none() {
        let test_file = TestProfilePath::new();
        fs::write(&test_file.path, "creditor =").expect("write invalid profile");

        assert!(load_user_profile_from_path(&test_file.path).is_none());
    }

    #[test]
    fn loading_a_profile_with_an_invalid_field_type_returns_none() {
        let test_file = TestProfilePath::new();
        fs::write(&test_file.path, "creditor = 'not a creditor'").expect("write invalid profile");

        assert!(load_user_profile_from_path(&test_file.path).is_none());
    }

    #[test]
    fn loading_a_profile_with_missing_entries_uses_defaults() {
        let test_file = TestProfilePath::new();
        fs::write(&test_file.path, "").expect("write empty profile");

        let loaded_profile = load_user_profile_from_path(&test_file.path)
            .expect("load profile with missing entries");

        assert!(loaded_profile.creditor.is_none());
        assert!(loaded_profile.connection.is_none());
    }
}
