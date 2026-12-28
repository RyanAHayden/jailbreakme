import OSLog
import SwiftUI
import WebKit

private let logger = Logger(subsystem: "dev.jailbreakme.app", category: "slider")

struct WebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(
            WeakScriptMessageHandler(delegate: context.coordinator),
            name: "slider"
        )

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.allowsLinkPreview = false

        if let webDir = Bundle.main.url(forResource: "Web", withExtension: nil) {
            let indexURL = webDir.appendingPathComponent("index.html")
            context.coordinator.webDir = webDir
            context.coordinator.indexURL = indexURL
            webView.loadFileURL(indexURL, allowingReadAccessTo: webDir)
        } else {
            logger.error("Bundled Web resource directory not found")
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "slider")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var webDir: URL?
        var indexURL: URL?

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "slider" else { return }
            if let action = message.body as? String, action == "release" {
                SliderBridge.sliderReleased()
                sliderReleased()
            }
        }

        func sliderReleased() {
            logger.info("Slider released")
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // info.html links back to "/" which resolves to "file:///" under loadFileURL;
            // route it back to the bundled index.html without modifying the static site.
            if let url = navigationAction.request.url,
               url.isFileURL,
               url.path == "/",
               let indexURL,
               let webDir {
                decisionHandler(.cancel)
                webView.loadFileURL(indexURL, allowingReadAccessTo: webDir)
                return
            }
            decisionHandler(.allow)
        }
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}
