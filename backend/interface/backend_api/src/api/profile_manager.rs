use std::path::Path;

use super::{
    system_profile::{
        SystemProfile, get_system_profile_config_path, load_system_profile_from_path,
        save_system_profile_to_path,
    },
    user_profile::{
        UserProfile, get_user_profile_config_path, load_user_profile_from_path,
        save_user_profile_to_path,
    },
};

#[derive(Debug, Default)]
pub struct ProfileManager {
    pub user_profile: UserProfile,
    pub system_profile: SystemProfile,
}

pub fn load_profile_manager() -> Option<ProfileManager> {
    load_profile_manager_from_paths(
        &get_user_profile_config_path(),
        &get_system_profile_config_path(),
    )
}

fn load_profile_manager_from_paths(
    user_profile_path: &Path,
    system_profile_path: &Path,
) -> Option<ProfileManager> {
    let user_profile = load_user_profile_from_path(user_profile_path);
    let system_profile = load_system_profile_from_path(system_profile_path);
    if user_profile.is_none() && system_profile.is_none() {
        return None;
    }

    Some(ProfileManager {
        user_profile: user_profile.unwrap_or_default(),
        system_profile: system_profile.unwrap_or_default(),
    })
}

pub fn save_profile_manager(profile: ProfileManager) {
    save_profile_manager_to_paths(
        profile,
        &get_user_profile_config_path(),
        &get_system_profile_config_path(),
    );
}

fn save_profile_manager_to_paths(
    profile: ProfileManager,
    user_profile_path: &Path,
    system_profile_path: &Path,
) {
    save_user_profile_to_path(profile.user_profile, user_profile_path);
    save_system_profile_to_path(profile.system_profile, system_profile_path);
}

#[cfg(test)]
mod tests {
    use std::{
        collections::HashSet,
        fs,
        path::PathBuf,
        sync::atomic::{AtomicUsize, Ordering},
    };

    use super::super::{
        feature::Feature, system_profile::SystemProfile, user_profile::UserProfile,
    };
    use super::{ProfileManager, load_profile_manager_from_paths, save_profile_manager_to_paths};

    struct TestProfilePaths {
        user: PathBuf,
        system: PathBuf,
    }

    impl TestProfilePaths {
        fn new() -> Self {
            static NEXT_ID: AtomicUsize = AtomicUsize::new(0);
            let prefix = format!(
                "green3neo-profile-manager-test-{}-{}",
                std::process::id(),
                NEXT_ID.fetch_add(1, Ordering::Relaxed)
            );
            let temp_dir = std::env::temp_dir();

            Self {
                user: temp_dir.join(format!("{prefix}-user.toml")),
                system: temp_dir.join(format!("{prefix}-system.toml")),
            }
        }
    }

    impl Drop for TestProfilePaths {
        fn drop(&mut self) {
            for path in [&self.user, &self.system] {
                if path.exists() {
                    fs::remove_file(path).expect("remove isolated profile test file");
                }
            }
        }
    }

    #[test]
    fn loading_returns_none_when_both_profiles_are_missing() {
        let paths = TestProfilePaths::new();

        assert!(load_profile_manager_from_paths(&paths.user, &paths.system).is_none());
    }

    #[test]
    fn loading_a_single_profile_defaults_the_missing_profile() {
        let user_only_paths = TestProfilePaths::new();
        fs::write(
            &user_only_paths.user,
            r#"requested_features = ["MemberView"]"#,
        )
        .expect("write user profile");

        let user_only =
            load_profile_manager_from_paths(&user_only_paths.user, &user_only_paths.system)
                .expect("load manager with user profile");
        assert!(
            user_only
                .user_profile
                .requested_features
                .contains(&Feature::MemberView)
        );
        assert!(user_only.system_profile.requested_features.is_empty());

        let system_only_paths = TestProfilePaths::new();
        fs::write(
            &system_only_paths.system,
            r#"requested_features = ["Profiles"]"#,
        )
        .expect("write system profile");

        let system_only =
            load_profile_manager_from_paths(&system_only_paths.user, &system_only_paths.system)
                .expect("load manager with system profile");
        assert!(system_only.user_profile.requested_features.is_empty());
        assert!(
            system_only
                .system_profile
                .requested_features
                .contains(&Feature::Profiles)
        );
    }

    #[test]
    fn saving_and_loading_preserves_both_profiles() {
        let paths = TestProfilePaths::new();
        let profile = ProfileManager {
            user_profile: UserProfile {
                requested_features: HashSet::from([Feature::MemberView]),
                ..UserProfile::default()
            },
            system_profile: SystemProfile {
                requested_features: HashSet::from([Feature::Profiles]),
            },
        };

        save_profile_manager_to_paths(profile, &paths.user, &paths.system);
        let loaded = load_profile_manager_from_paths(&paths.user, &paths.system)
            .expect("load saved profiles");

        assert!(
            loaded
                .user_profile
                .requested_features
                .contains(&Feature::MemberView)
        );
        assert!(
            loaded
                .system_profile
                .requested_features
                .contains(&Feature::Profiles)
        );
    }
}
