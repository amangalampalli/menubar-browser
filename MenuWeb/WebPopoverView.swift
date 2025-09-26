//
//  WebPopoverView.swift
//

import SwiftUI
import WebKit

struct WebPopoverView: NSViewRepresentable {

    // Bridge so AppDelegate can ask us to reload
    final class ReloadBridge { weak var webView: WKWebView? }
    private let bridge = ReloadBridge()

    // Called by AppDelegate when you hit “Open” in Settings or choose Reload
    func triggerReload() {
        guard let web = bridge.webView else { return }
        if let url = URL(string: UserDefaults.standard.string(forKey: "targetURL") ?? "https://example.com") {
            web.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
        } else {
            web.reload()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> HoverChromeContainer {
        // Persistent cookies/cache
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = .all

        // JS to save scroll + current route
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "scroll")
        controller.addUserScript(WKUserScript(
            source: Self.scrollCaptureJS,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        config.userContentController = controller

        let web = WKWebView(frame: .zero, configuration: config)
        bridge.webView = web
        web.navigationDelegate = context.coordinator

        // Load saved URL
        let urlStr = UserDefaults.standard.string(forKey: "targetURL") ?? "https://example.com"
        if let url = URL(string: urlStr) {
            web.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
        }

        // Save scroll before sleep/close
        NotificationCenter.default.addObserver(forName: .saveScrollPosition, object: nil, queue: .main) { _ in
            web.evaluateJavaScript("window.webkit.messageHandlers.scroll.postMessage({x:window.scrollX,y:window.scrollY,href:location.href});", completionHandler: nil)
        }

        let container = HoverChromeContainer(webView: web)
        return container
    }

    func updateNSView(_ nsView: HoverChromeContainer, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private var pendingRestore = true

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "scroll",
                  let dict = message.body as? [String: Any] else { return }
            if let x = dict["x"] as? Double { UserDefaults.standard.set(x, forKey: "scrollX") }
            if let y = dict["y"] as? Double { UserDefaults.standard.set(y, forKey: "scrollY") }
            if let href = dict["href"] as? String { UserDefaults.standard.set(href, forKey: "lastHref") }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard pendingRestore else { return }
            pendingRestore = false

            // If we saved a route on this origin, go there first
            if let lastHref = UserDefaults.standard.string(forKey: "lastHref"),
               let current = webView.url,
               let last = URL(string: lastHref),
               last.scheme == current.scheme, last.host == current.host,
               last.absoluteString != current.absoluteString {
                webView.load(URLRequest(url: last))
                pendingRestore = true
                return
            }

            // Then restore scroll position
            let x = UserDefaults.standard.double(forKey: "scrollX")
            let y = UserDefaults.standard.double(forKey: "scrollY")
            webView.evaluateJavaScript("window.scrollTo(\(x), \(y));", completionHandler: nil)
        }
    }

    private static let scrollCaptureJS = """
    function saveScroll(){
      try{
        window.webkit?.messageHandlers?.scroll?.postMessage({x:window.scrollX,y:window.scrollY,href:location.href});
      }catch(e){}
    }
    let _scTo=null;
    window.addEventListener('scroll', ()=>{ clearTimeout(_scTo); _scTo=setTimeout(saveScroll,150); }, {passive:true});
    document.addEventListener('visibilitychange', ()=>{ if(document.hidden) saveScroll(); });
    window.addEventListener('beforeunload', saveScroll);
    """
}

// Overlay chrome that only appears on hover near the edges.
final class HoverChromeContainer: NSView {
    let webView: WKWebView

    private let backButton = NSButton()
    private let forwardButton = NSButton()
    private var tracking: NSTrackingArea?

    private var isNavVisible = false

    private var navObservation: [NSKeyValueObservation] = []

    init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        configureWebView()
        configureButtons()
        observeNavigationState()

        addSubview(webView)
        addSubview(backButton)
        addSubview(forwardButton)

        setupConstraints()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        navObservation.forEach { $0.invalidate() }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let options: NSTrackingArea.Options = [.activeInKeyWindow, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect]
        tracking = NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil)
        if let tracking { addTrackingArea(tracking) }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        toggleNavigation(visible: false)
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        updateChromeVisibility(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        updateChromeVisibility(at: convert(event.locationInWindow, from: nil))
    }

    private func updateChromeVisibility(at point: NSPoint) {
        let nearLeft = point.x < 60

        toggleNavigation(visible: nearLeft)
    }

    private func configureWebView() {
        webView.translatesAutoresizingMaskIntoConstraints = false
    }

    private func configureButtons() {
        backButton.bezelStyle = .texturedRounded
        backButton.image = NSImage(systemSymbolName: "chevron.backward", accessibilityDescription: "Back")
        backButton.imagePosition = .imageOnly
        backButton.target = self
        backButton.action = #selector(goBack)
        backButton.alphaValue = 0
        backButton.isBordered = true

        forwardButton.bezelStyle = .texturedRounded
        forwardButton.image = NSImage(systemSymbolName: "chevron.forward", accessibilityDescription: "Forward")
        forwardButton.imagePosition = .imageOnly
        forwardButton.target = self
        forwardButton.action = #selector(goForward)
        forwardButton.alphaValue = 0
        forwardButton.isBordered = true
    }

    private func setupConstraints() {
        backButton.translatesAutoresizingMaskIntoConstraints = false
        forwardButton.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),

            backButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            backButton.topAnchor.constraint(equalTo: topAnchor, constant: 12),

            forwardButton.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 8),
            forwardButton.centerYAnchor.constraint(equalTo: backButton.centerYAnchor)
        ])
    }

    private func observeNavigationState() {
        let backObs = webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] webView, _ in
            self?.backButton.isEnabled = webView.canGoBack
        }
        let forwardObs = webView.observe(\.canGoForward, options: [.initial, .new]) { [weak self] webView, _ in
            self?.forwardButton.isEnabled = webView.canGoForward
        }
        navObservation = [backObs, forwardObs]
    }

    private func toggleNavigation(visible: Bool) {
        guard visible != isNavVisible else { return }
        isNavVisible = visible
        let alpha: CGFloat = visible ? 1 : 0
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            backButton.animator().alphaValue = alpha
            forwardButton.animator().alphaValue = alpha
        }
    }

    @objc private func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    @objc private func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }
}
