import OSLog

/// Placeholder for the Terminus integration: once the exploit sources are
/// compiled into the app, the slider release calls the Terminus demo's public
/// API (RemoteCallRun) from here. Until then it only logs.
enum SliderBridge {
    private static let logger = Logger(subsystem: "dev.jailbreakme.app", category: "slider")

    static func sliderReleased() {
        logger.info("Slider released (placeholder: Terminus not wired yet)")
    }
}
