use std::{collections::HashSet, path::{Path, PathBuf}};
use log::warn;
use serde::{Deserialize, Serialize};

use super::feature::{ALWAYS_ON_FEATURES, Feature, get_feature_description, normalize_profile_features};

#[derive(Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct SystemProfile {
    pub requested_features: HashSet<Feature>,
}

impl SystemProfile {
    fn normalize_features(&mut self) -> HashSet<Feature> {
        normalize_profile_features(&mut self.requested_features, &ALWAYS_ON_FEATURES,
            |feature| get_feature_description(feature.clone()).is_system_feature)
    }
}


pub(super) fn get_system_profile_config_path() -> PathBuf {
    super::internal::system_profile_config_path()
}

pub(super) fn load_system_profile_from_path(path: &Path) -> Option<SystemProfile> {
    let mut profile: SystemProfile =
        super::internal::load_profile_from_path(path, "system profile")?;
    let added = profile.normalize_features();
    if !added.is_empty() { warn!("Added required system features {:?} while loading system profile", added); }
    Some(profile)
}

pub(super) fn save_system_profile_to_path(profile: SystemProfile, path: &Path) {
    super::internal::save_profile_to_path(profile, path, "system profile");
}

#[cfg(test)]
mod tests {
    use std::{
        fs,
        path::PathBuf,
        sync::atomic::{AtomicUsize, Ordering},
    };

    use super::super::feature::{ALWAYS_ON_FEATURES, Feature};
    use super::{SystemProfile, load_system_profile_from_path, save_system_profile_to_path};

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
