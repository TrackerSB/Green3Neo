pub mod api;

#[allow(clippy::all)]
mod frb_generated;
mod profile;
mod system_profile;
mod user_profile;

pub use system_profile::SystemProfile;
pub use user_profile::UserProfile;
