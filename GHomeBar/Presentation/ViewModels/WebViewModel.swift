//
//  WebViewModel.swift
//  GHomeBar
//

import Foundation
import WebKit
import Combine

@MainActor
final class WebViewModel: NSObject, ObservableObject {
    @Published var isLoaded = false
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false

    let homeURL: URL
    let signInURL = URL(string: "https://accounts.google.com/ServiceLogin?continue=https://home.google.com")!
    let webView: WKWebView

    private static let safariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    private let allowedHostSuffixes = [
        "google.com",
        "gstatic.com",
        "googleusercontent.com",
        "googleapis.com",
        "youtube.com"
    ]

    init(url: URL) {
        self.homeURL = url

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        self.webView = WKWebView(frame: .zero, configuration: config)
        super.init()

        self.webView.customUserAgent = Self.safariUserAgent
        self.webView.navigationDelegate = self
        self.webView.uiDelegate = self
        self.webView.allowsBackForwardNavigationGestures = true

        goHome()
        isLoaded = true
    }

    func goHome() {
        webView.load(URLRequest(url: homeURL))
    }

    func goToSignIn() {
        webView.load(URLRequest(url: signInURL))
    }

    func reload() {
        if webView.url != nil {
            webView.reload()
        } else {
            goHome()
        }
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    func goForward() {
        if webView.canGoForward { webView.goForward() }
    }

    func resetCookiesAndSignIn() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()

        dataStore.removeData(ofTypes: types, modifiedSince: .distantPast) { [weak self] in
            Task { @MainActor in
                self?.goToSignIn()
            }
        }
    }

    private func updateNavigationState() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    private func isGoogleHost(_ host: String) -> Bool {
        let lower = host.lowercased()
        return allowedHostSuffixes.contains { lower == $0 || lower.hasSuffix("." + $0) }
    }
}

extension WebViewModel: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }

        // Open non-web schemes externally if needed
        if scheme != "http" && scheme != "https" {
            decisionHandler(.allow)
            return
        }

        // Always allow Google Home, accounts.google.com, OAuth, and related assets in-app
        if let host = url.host, isGoogleHost(host) {
            decisionHandler(.allow)
            return
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        updateNavigationState()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        updateNavigationState()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        updateNavigationState()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        updateNavigationState()
    }
}

extension WebViewModel: WKUIDelegate {
    // Handle target="_blank" and window.open(...) links (e.g., Google Sign-In popups) in the same view
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil || !(navigationAction.targetFrame?.isMainFrame ?? false) {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
