use std::{
    collections::HashSet,
    path::{Path, PathBuf},
};

use backend_paths::paths::get_user_config_dir;
use config::{FileFormat, FileStoredFormat};
use log::warn;
use serde::{Deserialize, Serialize};

use crate::api::feature::{ALWAYS_ON_FEATURES, Feature, get_feature_description};
use crate::profile::{load_profile_from_path, normalize_profile_features, save_profile_to_path};

#[derive(Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct SystemProfile {
    pub requested_features: HashSet<Feature>,
}

impl SystemProfile {
    fn normalize_features(&mut self) -> HashSet<Feature> {
        normalize_profile_features(
            &mut self.requested_features,
            &ALWAYS_ON_FEATURES,
            |feature| get_feature_description(feature.clone()).is_system_feature,
        )
    }
}

static SYSTEM_PROFILE_CONFIG_FILE_STEM: &str = "system_profile";
static SYSTEM_PROFILE_CONFIG_FILE_FORMAT: FileFormat = FileFormat::Toml;

pub(crate) fn get_system_profile_config_path() -> PathBuf {
    get_user_config_dir()
        .join(SYSTEM_PROFILE_CONFIG_FILE_STEM)
        .with_extension(SYSTEM_PROFILE_CONFIG_FILE_FORMAT.file_extensions()[0])
}

pub(crate) fn load_system_profile_from_path(config_save_path: &Path) -> Option<SystemProfile> {
    let mut profile: SystemProfile = load_profile_from_path(config_save_path, "system profile")?;
    let added_features = profile.normalize_features();
    if !added_features.is_empty() {
        warn!(
            "Added required system features {:?} while loading system profile",
            added_features
        );
    }

    Some(profile)
}

pub(crate) fn save_system_profile_to_path(profile: SystemProfile, config_save_path: &Path) {
    save_profile_to_path(profile, config_save_path, "system profile");
}

#[cfg(test)]
mod tests {
    use std::{
        fs,
        path::PathBuf,
        sync::atomic::{AtomicUsize, Ordering},
    };

    use super::{SystemProfile, load_system_profile_from_path, save_system_profile_to_path};
    use crate::api::feature::{ALWAYS_ON_FEATURES, Feature};

    struct TestSystemProfilePath {
        path: PathBuf,
    }

    impl TestSystemProfilePath {
        fn new() -> Self {
            static NEXT_ID: AtomicUsize = AtomicUsize::new(0);
            Self {
                path: std::env::temp_dir().join(format!(
                    "green3neo-system-profile-test-{}-{}.toml",
                    std::process::id(),
                    NEXT_ID.fetch_add(1, Ordering::Relaxed)
                )),
            }
        }
    }

    impl Drop for TestSystemProfilePath {
        fn drop(&mut self) {
            if self.path.exists() {
                fs::remove_file(&self.path).expect("remove isolated system profile test file");
            }
        }
    }

    #[test]
    fn saved_system_profile_can_be_loaded_with_always_on_features() {
        let test_file = TestSystemProfilePath::new();
        let profile = SystemProfile::default();

        save_system_profile_to_path(profile, &test_file.path);
        let loaded_profile =
            load_system_profile_from_path(&test_file.path).expect("load saved system profile");

        for feature in ALWAYS_ON_FEATURES.iter() {
            assert!(loaded_profile.requested_features.contains(feature));
        }
    }

    #[test]
    fn loading_a_missing_system_profile_returns_none() {
        let test_file = TestSystemProfilePath::new();

        assert!(load_system_profile_from_path(&test_file.path).is_none());
    }

    #[test]
    fn loading_malformed_system_profile_returns_none() {
        let test_file = TestSystemProfilePath::new();
        fs::write(&test_file.path, "requested_features = [").expect("write invalid system profile");

        assert!(load_system_profile_from_path(&test_file.path).is_none());
    }

    #[test]
    fn system_profile_does_not_add_profile_features() {
        let test_file = TestSystemProfilePath::new();
        fs::write(&test_file.path, "requested_features = [\"MemberView\"]")
            .expect("write system profile with profile feature");

        let loaded_profile =
            load_system_profile_from_path(&test_file.path).expect("load system profile");

        assert!(
            !loaded_profile
                .requested_features
                .contains(&Feature::MemberView)
        );
    }

    #[test]
    fn loading_a_system_profile_removes_profile_features_and_adds_dependencies() {
        let test_file = TestSystemProfilePath::new();
        fs::write(
            &test_file.path,
            r#"requested_features = ["FeatureSettings", "SepaManagementMode"]"#,
        )
        .expect("write system profile with profile feature");

        let loaded_profile =
            load_system_profile_from_path(&test_file.path).expect("load system profile");

        assert!(
            loaded_profile
                .requested_features
                .contains(&Feature::FeatureSettings)
        );
        assert!(
            loaded_profile
                .requested_features
                .contains(&Feature::Profiles)
        );
        assert!(
            !loaded_profile
                .requested_features
                .contains(&Feature::SepaManagementMode)
        );
        assert!(
            !loaded_profile
                .requested_features
                .contains(&Feature::MemberView)
        );
    }
}
