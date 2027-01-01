use flutter_rust_bridge::frb;

#[frb(init)]
pub fn init_app() {
    super::logging::init_logging();
}
