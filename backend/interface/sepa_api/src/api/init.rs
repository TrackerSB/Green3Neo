use flutter_rust_bridge::frb;

#[frb(init)]
pub fn init_app() {
    super::internal::init_app();
}
