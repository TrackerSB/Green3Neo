use std::{
    collections::{HashSet, VecDeque},
    fs,
    path::{Path, PathBuf},
};

use backend_paths::paths::get_user_config_dir;
use config::{FileFormat, FileStoredFormat};
use serde::{Deserialize, Serialize};

use super::feature::{get_feature_description, Feature, ALWAYS_ON_FEATURES};

static SYSTEM_CONFIG_FILE_STEM: &str = "system";
static FEATURE_CONFIG_FILE_FORMAT: FileFormat = FileFormat::Toml;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FeatureScope {
    Profile,
    System,
}

#[derive(Debug, Default, Serialize, Deserialize)]
#[serde(default)]
struct FeatureConfig {
    features: HashSet<Feature>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum FeatureManagerError {
    ReadConfig(String),
    WriteConfig(String),
    InvalidProfileDependency(Feature, Feature),
    InvalidSystemDependency(Feature, Feature),
    NonSystemFeatureInSystemConfig(Feature),
    DependencyCycle(Vec<Feature>),
}

pub struct FeatureManager {
    scope: FeatureScope,
    config_path: PathBuf,
}

impl FeatureManager {
    pub fn profile() -> Self {
        Self {
            scope: FeatureScope::Profile,
            config_path: get_user_config_dir()
                .join("profile")
                .with_extension(FEATURE_CONFIG_FILE_FORMAT.file_extensions()[0]),
        }
    }

    pub fn system() -> Self {
        Self {
            scope: FeatureScope::System,
            config_path: get_user_config_dir()
                .join(SYSTEM_CONFIG_FILE_STEM)
                .with_extension(FEATURE_CONFIG_FILE_FORMAT.file_extensions()[0]),
        }
    }

    pub fn profile_at(config_path: impl Into<PathBuf>) -> Self {
        Self {
            scope: FeatureScope::Profile,
            config_path: config_path.into(),
        }
    }

    pub fn system_at(config_path: impl Into<PathBuf>) -> Self {
        Self {
            scope: FeatureScope::System,
            config_path: config_path.into(),
        }
    }

    pub fn scope(&self) -> FeatureScope {
        self.scope
    }

    pub fn config_path(&self) -> &Path {
        &self.config_path
    }

    pub fn normalize(
        &self,
        mut features: HashSet<Feature>,
    ) -> Result<HashSet<Feature>, FeatureManagerError> {
        if self.scope == FeatureScope::System {
            for feature in ALWAYS_ON_FEATURES.iter() {
                features.insert(feature.clone());
            }
            for feature in &features {
                if !get_feature_description(feature.clone()).is_system_feature {
                    return Err(FeatureManagerError::NonSystemFeatureInSystemConfig(
                        feature.clone(),
                    ));
                }
            }
        } else {
            features.retain(|feature| !get_feature_description(feature.clone()).is_system_feature);
        }
        let mut normalized = features;

        self.validate_dependency_types(&normalized)?;
        self.validate_no_cycles(&normalized)?;

        let mut features_to_check: VecDeque<_> = normalized.iter().cloned().collect();
        while let Some(feature) = features_to_check.pop_front() {
            for dependency in get_feature_description(feature.clone()).dependencies {
                let dependency_description = get_feature_description(dependency.clone());
                if self.scope == FeatureScope::System {
                    if !dependency_description.is_system_feature {
                        return Err(FeatureManagerError::InvalidSystemDependency(
                            feature, dependency,
                        ));
                    }
                    if normalized.insert(dependency.clone()) {
                        features_to_check.push_back(dependency);
                    }
                } else if !dependency_description.is_system_feature
                    && normalized.insert(dependency.clone())
                {
                    features_to_check.push_back(dependency);
                }
            }
        }

        self.validate_dependency_types(&normalized)?;
        self.validate_no_cycles(&normalized)?;
        Ok(normalized)
    }

    pub fn load(&self) -> Result<HashSet<Feature>, FeatureManagerError> {
        let serialized = match fs::read_to_string(&self.config_path) {
            Ok(serialized) => serialized,
            Err(error)
                if error.kind() == std::io::ErrorKind::NotFound
                    && self.scope == FeatureScope::System =>
            {
                let config = FeatureConfig::default();
                return self.normalize(config.features);
            }
            Err(error) => {
                return Err(FeatureManagerError::ReadConfig(format!(
                    "Could not read '{}' due to '{}'",
                    self.config_path.display(),
                    error
                )));
            }
        };

        let mut config: FeatureConfig = toml::from_str(&serialized).map_err(|error| {
            FeatureManagerError::ReadConfig(format!(
                "Could not deserialize feature config from '{}' due to '{}'",
                self.config_path.display(),
                error
            ))
        })?;

        if self.scope == FeatureScope::System {
            config.features.insert(Feature::Profiles);
            config.features.insert(Feature::FeatureSettings);
        }

        self.normalize(config.features)
    }

    pub fn load_profile_features(
        &self,
        profile_features: HashSet<Feature>,
    ) -> Result<HashSet<Feature>, FeatureManagerError> {
        debug_assert_eq!(self.scope, FeatureScope::Profile);
        self.normalize(profile_features)
    }

    pub fn save(&self, features: &HashSet<Feature>) -> Result<(), FeatureManagerError> {
        let normalized = self.normalize(features.clone())?;
        let config = FeatureConfig {
            features: normalized,
        };
        let serialized = toml::to_string_pretty(&config).map_err(|error| {
            FeatureManagerError::WriteConfig(format!(
                "Could not serialize feature config due to '{}'",
                error
            ))
        })?;

        fs::write(&self.config_path, serialized).map_err(|error| {
            FeatureManagerError::WriteConfig(format!(
                "Could not write '{}' due to '{}'",
                self.config_path.display(),
                error
            ))
        })
    }

    fn validate_dependency_types(
        &self,
        features: &HashSet<Feature>,
    ) -> Result<(), FeatureManagerError> {
        for feature in features {
            let description = get_feature_description(feature.clone());
            for dependency in description.dependencies {
                let dependency_description = get_feature_description(dependency.clone());

                if self.scope == FeatureScope::System && !dependency_description.is_system_feature {
                    return Err(FeatureManagerError::InvalidSystemDependency(
                        feature.clone(),
                        dependency,
                    ));
                }

                if self.scope == FeatureScope::Profile
                    && description.is_system_feature
                    && dependency_description.is_system_feature
                {
                    continue;
                }

                if self.scope == FeatureScope::Profile
                    && description.is_system_feature
                    && !dependency_description.is_system_feature
                {
                    return Err(FeatureManagerError::InvalidProfileDependency(
                        feature.clone(),
                        dependency,
                    ));
                }
            }
        }

        Ok(())
    }

    fn validate_no_cycles(&self, features: &HashSet<Feature>) -> Result<(), FeatureManagerError> {
        for start in features {
            let mut trail = Vec::new();
            let mut visited = HashSet::new();
            self.visit(start.clone(), features, &mut trail, &mut visited)?;
        }
        Ok(())
    }

    fn visit(
        &self,
        feature: Feature,
        features: &HashSet<Feature>,
        trail: &mut Vec<Feature>,
        visited: &mut HashSet<Feature>,
    ) -> Result<(), FeatureManagerError> {
        if trail.contains(&feature) {
            let cycle_start = trail.iter().position(|item| item == &feature).unwrap();
            let mut cycle = trail[cycle_start..].to_vec();
            cycle.push(feature);
            return Err(FeatureManagerError::DependencyCycle(cycle));
        }
        if visited.contains(&feature) {
            return Ok(());
        }
        if !features.contains(&feature) {
            return Ok(());
        }

        trail.push(feature.clone());
        for dependency in get_feature_description(feature.clone()).dependencies {
            self.visit(dependency, features, trail, visited)?;
        }
        trail.pop();
        visited.insert(feature);
        Ok(())
    }
}

pub fn get_system_config_path() -> PathBuf {
    get_user_config_dir()
        .join(SYSTEM_CONFIG_FILE_STEM)
        .with_extension(FEATURE_CONFIG_FILE_FORMAT.file_extensions()[0])
}

#[cfg(test)]
mod tests {
    use std::{
        fs,
        path::PathBuf,
        sync::atomic::{AtomicUsize, Ordering},
    };

    use super::{FeatureManager, FeatureManagerError};
    use crate::api::feature::{Feature, ALWAYS_ON_FEATURES};
    use std::collections::HashSet;

    struct TestConfigPath {
        path: PathBuf,
    }

    impl TestConfigPath {
        fn new(stem: &str) -> Self {
            static NEXT_ID: AtomicUsize = AtomicUsize::new(0);
            Self {
                path: std::env::temp_dir().join(format!(
                    "green3neo-feature-manager-test-{}-{}-{}.toml",
                    stem,
                    std::process::id(),
                    NEXT_ID.fetch_add(1, Ordering::Relaxed)
                )),
            }
        }
    }

    impl Drop for TestConfigPath {
        fn drop(&mut self) {
            if self.path.exists() {
                fs::remove_file(&self.path).expect("remove isolated feature config");
            }
        }
    }

    #[test]
    fn profile_features_add_profile_dependencies_and_exclude_system_features() {
        let manager = FeatureManager::profile();
        let features = manager
            .normalize(HashSet::from([Feature::SepaManagementMode]))
            .expect("normalize profile features");

        assert!(features.contains(&Feature::SepaManagementMode));
        assert!(features.contains(&Feature::MemberView));
        assert!(features.contains(&Feature::SepaGenerationWizard));
        assert!(!features.contains(&Feature::Profiles));
        assert!(!features.contains(&Feature::FeatureSettings));
    }

    #[test]
    fn system_features_reject_profile_dependencies() {
        let manager = FeatureManager::system();
        assert!(matches!(
            manager.normalize(HashSet::from([Feature::MemberView])),
            Err(FeatureManagerError::NonSystemFeatureInSystemConfig(_))
        ));
    }

    #[test]
    fn system_features_save_and_load() {
        let test_file = TestConfigPath::new("system");
        let manager = FeatureManager::system_at(&test_file.path);
        manager
            .save(&HashSet::from([Feature::FeatureSettings]))
            .expect("save system features");

        let loaded = manager.load().expect("load system features");
        assert!(loaded.contains(&Feature::FeatureSettings));
        assert!(loaded.contains(&Feature::Profiles));
        for feature in ALWAYS_ON_FEATURES.iter() {
            assert!(loaded.contains(feature));
        }
    }

    #[test]
    fn missing_system_config_loads_always_on_features() {
        let test_file = TestConfigPath::new("missing-system");
        let manager = FeatureManager::system_at(&test_file.path);
        let loaded = manager.load().expect("load default system features");

        for feature in ALWAYS_ON_FEATURES.iter() {
            assert!(loaded.contains(feature));
        }
    }
}
