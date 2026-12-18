//
//  WebViewModel.swift
//  GHomeBar
//

import Foundation
import AppKit
import WebKit
import Combine

@MainActor
final class WebViewModel: NSObject, ObservableObject {
    @Published var isLoaded = false
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false

    let webView: WKWebView

    private let homeURL: URL

    /// Google account sign-in page that returns to Google Home afterwards.
    private static let signInURL: URL = {
        var c = URLComponents(string: "https://accounts.google.com/ServiceLogin")!
        c.queryItems = [URLQueryItem(name: "continue", value: "https://home.google.com/")]
        return c.url!
    }()

    /// A regular desktop Safari user agent. Google refuses sign-in from web
    /// views that don't look like a real browser (disallowed_useragent).
    private static let safariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/26.0 Safari/605.1.15"

    /// Hosts that may be shown inside the app. Links clicked by the user that
    /// point elsewhere open in the default browser instead.
    private static let allowedDomains = [
        "google.com", "gstatic.com", "googleusercontent.com",
        "googleapis.com", "youtube.com", "gvt1.com", "ggpht.com"
    ]

    init(url: URL) {
        self.homeURL = url

        let config = WKWebViewConfiguration()
        // Persistent store: cookies/sessions survive app restarts.
        config.websiteDataStore = WKWebsiteDataStore.default()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.customUserAgent = Self.safariUserAgent
        web.allowsBackForwardNavigationGestures = true
        self.webView = web

        super.init()

        web.navigationDelegate = self
        web.uiDelegate = self

        web.publisher(for: \.canGoBack)
            .receive(on: DispatchQueue.main)
            .assign(to: &$canGoBack)
        web.publisher(for: \.canGoForward)
            .receive(on: DispatchQueue.main)
            .assign(to: &$canGoForward)

        openStartPage()
        isLoaded = true
    }

    // MARK: - Actions

    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }
    func reload() { webView.reload() }

    /// Opens Google Home if a Google session exists, otherwise jumps straight
    /// to the Google sign-in page (the signed-out home.google.com landing page
    /// has no usable sign-in button in a small window).
    func openStartPage() {
        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
            let sessionNames: Set<String> = ["SID", "SAPISID", "__Secure-1PSID", "__Secure-3PSID"]
            let signedIn = cookies.contains {
                $0.domain.lowercased().hasSuffix("google.com") && sessionNames.contains($0.name)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                if signedIn {
                    self.webView.load(URLRequest(url: self.homeURL))
                } else {
                    self.signIn()
                }
            }
        }
    }

    func goHome() {
        openStartPage()
    }

    func signIn() {
        webView.load(URLRequest(url: Self.signInURL))
    }

    /// Deletes all cookies, caches and local storage for this app, then opens
    /// the Google sign-in page.
    func resetCookiesAndSignIn() {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.removeData(ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)) { [weak self] in
            DispatchQueue.main.async {
                self?.signIn()
            }
        }
    }

    // MARK: - Helpers

    private static func isAllowed(host: String?) -> Bool {
        guard let host = host?.lowercased() else { return true }
        for d in allowedDomains where host == d || host.hasSuffix("." + d) {
            return true
        }
        // Country domains such as accounts.google.de / google.co.uk
        return host.range(of: #"(^|\.)google\.[a-z]{2,3}(\.[a-z]{2})?$"#,
                          options: .regularExpression) != nil
    }
}

// MARK: - WKNavigationDelegate

extension WebViewModel: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .allow }
        let scheme = url.scheme?.lowercased() ?? ""

        // mailto:, tel:, etc. are handed to the system.
        if !["http", "https", "about", "blob", "data", "file"].contains(scheme) {
            NSWorkspace.shared.open(url)
            return .cancel
        }

        // Only links the user clicked are sent to the browser when they leave
        // Google. Redirects and form posts (the sign-in flow) always continue.
        if navigationAction.navigationType == .linkActivated,
           scheme.hasPrefix("http"),
           !Self.isAllowed(host: url.host) {
            NSWorkspace.shared.open(url)
            return .cancel
        }
        return .allow
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - WKUIDelegate

extension WebViewModel: WKUIDelegate {
    // target="_blank" and window.open(...) (used by sign-in popups): a menu bar
    // popover has no tabs or extra windows, so load them in the same web view.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil || navigationAction.targetFrame?.isMainFrame == false {
            if let url = navigationAction.request.url, url.scheme?.lowercased().hasPrefix("http") == true {
                webView.load(navigationAction.request)
            }
        }
        return nil
    }
}
