use std::path::Path;

use super::{system_profile::{SystemProfile, get_system_profile_config_path, load_system_profile_from_path, save_system_profile_to_path}, user_profile::{UserProfile, get_user_profile_config_path, load_user_profile_from_path, save_user_profile_to_path}};

#[derive(Debug, Default)]
pub struct ProfileManager {
    pub user_profile: UserProfile,
    pub system_profile: SystemProfile,
}

pub fn load_profile_manager() -> Option<ProfileManager> {
    load_profile_manager_from_paths(&get_user_profile_config_path(), &get_system_profile_config_path())
}

fn load_profile_manager_from_paths(user_path: &Path, system_path: &Path) -> Option<ProfileManager> {
    let user_profile = load_user_profile_from_path(user_path);
    let system_profile = load_system_profile_from_path(system_path);
    if user_profile.is_none() && system_profile.is_none() { return None; }
    Some(ProfileManager { user_profile: user_profile.unwrap_or_default(), system_profile: system_profile.unwrap_or_default() })
}

pub fn save_profile_manager(profile: ProfileManager) {
    save_profile_manager_to_paths(profile, &get_user_profile_config_path(), &get_system_profile_config_path());
}

fn save_profile_manager_to_paths(profile: ProfileManager, user_path: &Path, system_path: &Path) {
    save_user_profile_to_path(profile.user_profile, user_path);
    save_system_profile_to_path(profile.system_profile, system_path);
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::api::feature::Feature;
    use std::{collections::HashSet, fs, path::PathBuf, sync::atomic::{AtomicUsize, Ordering}};

    struct TempPaths { user: PathBuf, system: PathBuf }
    impl TempPaths {
        fn new() -> Self {
            static NEXT_ID: AtomicUsize = AtomicUsize::new(0);
            let prefix = format!("green3neo-profile-manager-test-{}-{}", std::process::id(), NEXT_ID.fetch_add(1, Ordering::Relaxed));
            let dir = std::env::temp_dir();
            Self { user: dir.join(format!("{prefix}-user.toml")), system: dir.join(format!("{prefix}-system.toml")) }
        }
    }
    impl Drop for TempPaths {
        fn drop(&mut self) {
            for path in [&self.user, &self.system] { let _ = fs::remove_file(path); }
        }
    }

    #[test]
    fn load_returns_none_when_both_profiles_are_missing() {
        let paths = TempPaths::new();
        assert!(load_profile_manager_from_paths(&paths.user, &paths.system).is_none());
    }

    #[test]
    fn save_and_load_preserves_profiles() {
        let paths = TempPaths::new();
        let manager = ProfileManager {
            user_profile: UserProfile { requested_features: HashSet::from([Feature::MemberView]), ..UserProfile::default() },
            system_profile: SystemProfile { requested_features: HashSet::from([Feature::Profiles]) },
        };
        save_profile_manager_to_paths(manager, &paths.user, &paths.system);
        let loaded = load_profile_manager_from_paths(&paths.user, &paths.system).unwrap();
        assert!(loaded.user_profile.requested_features.contains(&Feature::MemberView));
        assert!(loaded.system_profile.requested_features.contains(&Feature::Profiles));
    }
}
