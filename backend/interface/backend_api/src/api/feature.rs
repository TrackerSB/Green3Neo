use std::{collections::{HashSet, VecDeque}, sync::LazyLock};

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Hash, PartialEq, Eq, Serialize, Deserialize)]
pub enum Feature {
    FeatureSettings,
    MemberManagementMode,
    MemberManagementView,
    MemberView,
    Profiles,
    SepaGenerationWizard,
    SepaManagementMode,
    ViewManagementMode,
}

// The "profiles" features is always required since handling features itself is based on profiles
static BASE_FEATURE: Feature = Feature::Profiles;
pub(super) static ALWAYS_ON_FEATURES: LazyLock<HashSet<Feature>> =
    LazyLock::new(|| HashSet::from([BASE_FEATURE.clone(), Feature::FeatureSettings]));
// FIXME Verify that always on features are system features
// FIXME Verify that no system feature has a dependency to a profile feature

pub struct FeatureDescription {
    // FIXME Localize feature names
    pub name: String,
    pub dependencies: Vec<Feature>, // FIXME Ensure there are no duplicates
    pub is_system_feature: bool,
}

impl FeatureDescription {
    fn new(
        feature: Feature,
        name: String,
        mut dependencies: Vec<Feature>,
        is_system_feature: bool,
    ) -> Self {
        if feature != BASE_FEATURE.clone() {
            dependencies.push(BASE_FEATURE.clone());
        }

        Self {
            name: name,
            dependencies: dependencies,
            is_system_feature: is_system_feature,
        }
    }
}

// FIXME Detect cycles in dependencies
pub fn get_feature_description(feature: Feature) -> FeatureDescription {
    match feature {
        Feature::FeatureSettings => FeatureDescription::new(
            Feature::FeatureSettings,
            "featureSettings".to_owned(),
            vec![],
            true,
        ),
        Feature::MemberManagementMode => FeatureDescription::new(
            Feature::MemberManagementMode,
            "memberManagementMode".to_owned(),
            vec![Feature::MemberView],
            false,
        ),
        Feature::MemberManagementView => FeatureDescription::new(
            Feature::MemberManagementView,
            "memberManagementView".to_owned(),
            vec![],
            false,
        ),
        Feature::MemberView => {
            FeatureDescription::new(Feature::MemberView, "memberView".to_owned(), vec![], false)
        }
        Feature::Profiles => {
            FeatureDescription::new(Feature::Profiles, "profiles".to_owned(), vec![], true)
        }
        Feature::SepaGenerationWizard => FeatureDescription::new(
            Feature::SepaGenerationWizard,
            "sepaGenerationWizard".to_owned(),
            vec![],
            false,
        ),
        Feature::SepaManagementMode => FeatureDescription::new(
            Feature::SepaManagementMode,
            "sepaManagementMode".to_owned(),
            vec![Feature::MemberView, Feature::SepaGenerationWizard],
            false,
        ),
        Feature::ViewManagementMode => FeatureDescription::new(
            Feature::ViewManagementMode,
            "viewManagementMode".to_owned(),
            vec![Feature::MemberView],
            false,
        ),
    }
}

pub(super) fn normalize_profile_features(
    features: &mut HashSet<Feature>,
    always_on_features: &HashSet<Feature>,
    include_feature: impl Fn(&Feature) -> bool,
) -> HashSet<Feature> {
    let mut added_features = HashSet::new();
    let invalid_features: Vec<_> = features.iter().filter(|feature| !include_feature(feature)).cloned().collect();
    for feature in invalid_features { features.remove(&feature); }
    for feature in always_on_features {
        if include_feature(feature) && features.insert(feature.clone()) { added_features.insert(feature.clone()); }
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
