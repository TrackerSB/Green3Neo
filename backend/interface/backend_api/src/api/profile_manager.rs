use crate::{
    system_profile::{SystemProfile, load_system_profile, save_system_profile},
    user_profile::{UserProfile, load_user_profile, save_user_profile},
};

#[derive(Debug, Default)]
pub struct ProfileManager {
    pub user_profile: UserProfile,
    pub system_profile: SystemProfile,
}

pub fn load_profile_manager() -> Option<ProfileManager> {
    let user_profile = load_user_profile();
    let system_profile = load_system_profile();

    if user_profile.is_none() && system_profile.is_none() {
        return None;
    }

    Some(ProfileManager {
        user_profile: user_profile.unwrap_or_default(),
        system_profile: system_profile.unwrap_or_default(),
    })
}

pub fn save_profile_manager(profile: ProfileManager) {
    save_user_profile(profile.user_profile);
    save_system_profile(profile.system_profile);
}
