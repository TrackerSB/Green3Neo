use std::{
    collections::{HashSet, VecDeque},
    fs,
    path::Path,
};

use log::warn;
use serde::{Serialize, de::DeserializeOwned};

use super::feature::{Feature, get_feature_description};

pub(super) fn load_profile_from_path<T: DeserializeOwned>(
    config_save_path: &Path,
    profile_name: &str,
) -> Option<T> {
    let serialized_profile = fs::read_to_string(config_save_path);
    if serialized_profile.is_err() {
        warn!(
            "Could not read '{}' due to '{}'",
            config_save_path.display(),
            serialized_profile.err().unwrap()
        );
        return None;
    }

    let deserialized_profile = toml::from_str(serialized_profile.as_ref().unwrap());
    if deserialized_profile.is_err() {
        warn!(
            "Could not deserialize {} from string '{}' due to '{}'",
            profile_name,
            serialized_profile.unwrap(),
            deserialized_profile.err().unwrap()
        );
        return None;
    }

    Some(deserialized_profile.unwrap())
}

pub(super) fn save_profile_to_path<T: Serialize + std::fmt::Debug>(
    profile: T,
    config_save_path: &Path,
    profile_name: &str,
) {
    let serialized_profile = toml::to_string_pretty(&profile);
    if serialized_profile.is_err() {
        warn!(
            "Could not serialize {} '{:?}' due to '{}'",
            profile_name,
            profile,
            serialized_profile.err().unwrap()
        );
        return;
    }

    let write_result = fs::write(config_save_path, serialized_profile.as_ref().unwrap());
    if write_result.is_err() {
        warn!(
            "Could not write serialized {} '{}' to file '{}'",
            profile_name,
            serialized_profile.unwrap(),
            config_save_path.display()
        );
    }
}

pub(super) fn normalize_profile_features(
    features: &mut HashSet<Feature>,
    always_on_features: &HashSet<Feature>,
    include_feature: impl Fn(&Feature) -> bool,
) -> HashSet<Feature> {
    let mut added_features = HashSet::new();

    let invalid_features: Vec<_> = features
        .iter()
        .filter(|feature| !include_feature(feature))
        .cloned()
        .collect();
    for feature in invalid_features {
        features.remove(&feature);
    }

    for feature in always_on_features {
        if include_feature(feature) && features.insert(feature.clone()) {
            added_features.insert(feature.clone());
        }
    }

    let mut features_to_check: VecDeque<_> = features.iter().cloned().collect();
    while let Some(feature) = features_to_check.pop_front() {
        for dependency in get_feature_description(feature).dependencies {
            if include_feature(&dependency) && features.insert(dependency.clone()) {
                added_features.insert(dependency.clone());
                features_to_check.push_back(dependency);
            }
        }
    }

    added_features
}

#[cfg(test)]
mod tests {
    use std::collections::HashSet;

    use super::super::feature::Feature;
    use super::normalize_profile_features;

    #[test]
    fn normalization_filters_features_and_recursively_adds_allowed_dependencies() {
        let mut features = HashSet::from([Feature::FeatureSettings, Feature::MemberManagementMode]);
        let always_on_features = HashSet::from([Feature::MemberView]);

        let added_features =
            normalize_profile_features(&mut features, &always_on_features, |feature| {
                *feature != Feature::FeatureSettings
            });

        assert_eq!(
            features,
            HashSet::from([
                Feature::MemberManagementMode,
                Feature::MemberView,
                Feature::Profiles,
            ])
        );
        assert_eq!(
            added_features,
            HashSet::from([Feature::MemberView, Feature::Profiles])
        );
    }

    #[test]
    fn normalization_does_not_add_disallowed_always_on_or_dependency_features() {
        let mut features = HashSet::new();
        let always_on_features = HashSet::from([Feature::FeatureSettings]);

        let added_features =
            normalize_profile_features(&mut features, &always_on_features, |_| false);

        assert!(features.is_empty());
        assert!(added_features.is_empty());
    }
}
