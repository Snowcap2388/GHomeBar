//
//  WebViewModel.swift
//  GHomeBar
//
//  Sign-in fix: Google Home's signed-out landing page does not reliably
//  expose a sign-in control inside a small menu-bar web view, and a stock
//  WKWebView user agent has no Safari token, which Google treats as an
//  embedded browser. This model therefore:
//    * presents a Safari user-agent token,
//    * goes straight to Google sign-in when no Google session cookie exists,
//    * keeps popups (window.open / target="_blank") in the same web view,
//    * sends user-clicked non-Google links to the default browser, and
//    * exposes back / forward / reload / home / sign-in / reset actions.
//

import AppKit
import Combine
import Foundation
import WebKit

final class WebViewModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published var canGoBack = false
    @Published var canGoForward = false

    let webView: WKWebView

    private let homeURL: URL

    /// Google session cookies. Presence of any of these on a google.com
    /// domain means a previous sign-in is very likely still usable.
    private nonisolated static let sessionCookieNames: Set<String> = [
        "SID", "HSID", "SSID", "APISID", "SAPISID",
        "__Secure-1PSID", "__Secure-3PSID",
        "__Secure-1PAPISID", "__Secure-3PAPISID"
    ]

    /// Schemes the web view handles itself. Anything else (mailto:, tel:,
    /// app links) goes to the system. about:/blob:/data: must stay in-app:
    /// sending them to NSWorkspace opens junk in the default browser.
    private nonisolated static let inAppSchemes: Set<String> = [
        "http", "https", "about", "blob", "data", "javascript"
    ]

    init(url: URL) {
        self.homeURL = url

        let config = WKWebViewConfiguration()
        // Persistent store (this is also the WKWebView default; stating it
        // makes clear that cookies are meant to survive relaunches).
        config.websiteDataStore = .default()
        // Stock WKWebView sends "... (KHTML, like Gecko)" with no browser
        // token. Appending the Safari token makes the user agent match
        // desktop Safari, which Google sign-in accepts far more readily.
        config.applicationNameForUserAgent = Self.safariUserAgentToken()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        self.webView = WKWebView(frame: .zero, configuration: config)
        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true

        loadInitialPage()
    }

    // MARK: - User agent

    private static func safariUserAgentToken() -> String {
        // Safari's Version token: year-based (26) from macOS 26 onward,
        // and 18 / 17 / 16 on macOS 15 / 14 / 13 respectively.
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        let version: String
        switch major {
        case 26...:
            version = "26.0"
        case 15:
            version = "18.0"
        case 14:
            version = "17.0"
        default:
            version = "16.0"
        }
        return "Version/\(version) Safari/605.1.15"
    }

    // MARK: - URLs

    private var signInURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "accounts.google.com"
        components.path = "/ServiceLogin"
        components.queryItems = [
            URLQueryItem(name: "continue", value: homeURL.absoluteString)
        ]
        // URLComponents with the fixed values above always produces a URL;
        // fall back to Google Home rather than crashing if that ever changes.
        return components.url ?? homeURL
    }

    // MARK: - Actions

    func goBack() {
        webView.goBack()
        refreshNavigationState()
    }

    func goForward() {
        webView.goForward()
        refreshNavigationState()
    }

    func reload() {
        webView.reload()
    }

    func goHome() {
        webView.load(URLRequest(url: homeURL))
    }

    func signIn() {
        webView.load(URLRequest(url: signInURL))
    }

    /// Escape hatch if Google ever refuses sign-in in the web view.
    func openHomeInDefaultBrowser() {
        NSWorkspace.shared.open(homeURL)
    }

    /// Clears every cookie and cached site datum for this app, then goes
    /// to Google sign-in. Use this when a stale session loops or the
    /// signed-out landing page will not move.
    func resetCookiesAndSignIn() {
        let store = WKWebsiteDataStore.default()
        store.removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        ) { [weak self] in
            Task { @MainActor in
                self?.signIn()
            }
        }
    }

    // MARK: - Initial load

    private func loadInitialPage() {
        let cookieStore = WKWebsiteDataStore.default().httpCookieStore
        cookieStore.getAllCookies { [weak self] cookies in
            let hasSession = cookies.contains { cookie in
                Self.sessionCookieNames.contains(cookie.name)
                    && Self.isGoogleHost(cookie.domain)
            }
            Task { @MainActor in
                guard let self else { return }
                if hasSession {
                    self.goHome()
                } else {
                    self.signIn()
                }
            }
        }
    }

    private func refreshNavigationState() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    // MARK: - Host classification

    private nonisolated static func isGoogleHost(_ host: String) -> Bool {
        // Cookie domains arrive with a leading dot (".google.com").
        let normalized = host.hasPrefix(".") ? String(host.dropFirst()) : host
        let googleSuffixes = [
            "google.com", "gstatic.com", "googleusercontent.com",
            "googleapis.com", "youtube.com", "ytimg.com"
        ]
        return googleSuffixes.contains { suffix in
            normalized == suffix || normalized.hasSuffix("." + suffix)
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        // Non-web schemes (mailto:, tel:, app links) belong to the system.
        if let scheme = url.scheme?.lowercased(),
           !Self.inAppSchemes.contains(scheme) {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        // A link the user clicked that leaves Google opens in the default
        // browser. Redirects and form posts are never blocked, so the
        // sign-in flow (accounts.google.com and back) always proceeds.
        if navigationAction.navigationType == .linkActivated,
           let host = url.host,
           !Self.isGoogleHost(host) {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        refreshNavigationState()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshNavigationState()
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        refreshNavigationState()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    // MARK: - WKUIDelegate

    /// Popups have nowhere to go in a menu-bar window, so load them in the
    /// same web view instead of dropping them. External popup targets go
    /// to the default browser, matching clicked-link behaviour.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                if let host = url.host, !Self.isGoogleHost(host) {
                    NSWorkspace.shared.open(url)
                } else {
                    webView.load(navigationAction.request)
                }
            } else if !Self.inAppSchemes.contains(scheme) {
                NSWorkspace.shared.open(url)
            }
            // about:blank and similar popups are ignored: loading them
            // would replace the current page, and opening them externally
            // would put junk in the default browser.
        }
        return nil
    }
}
