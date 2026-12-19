//
//  ContentView.swift
//  GHomeBar
//
//  Toolbar adds back / forward / reload / home, and the menu gains
//  explicit Google Home, sign-in, and reset-cookies actions so a
//  signed-out session is always recoverable from inside the app.
//

import SwiftUI
import WebKit

struct ContentView: View {
    @ObservedObject var store: WebViewModel
    @State private var showAbout = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text("GHomeBar")
                        .font(.headline)

                    Spacer()

                    toolbarButton(
                        systemName: "chevron.left",
                        label: "Back",
                        isEnabled: store.canGoBack
                    ) {
                        store.goBack()
                    }

                    toolbarButton(
                        systemName: "chevron.right",
                        label: "Forward",
                        isEnabled: store.canGoForward
                    ) {
                        store.goForward()
                    }

                    toolbarButton(
                        systemName: "arrow.clockwise",
                        label: "Reload",
                        isEnabled: true
                    ) {
                        store.reload()
                    }

                    toolbarButton(
                        systemName: "house",
                        label: "Google Home",
                        isEnabled: true
                    ) {
                        store.goHome()
                    }

                    Menu {
                        Button("Go to Google Home") {
                            store.goHome()
                        }

                        Button("Sign In to Google") {
                            store.signIn()
                        }

                        Button("Reset Cookies & Sign In") {
                            store.resetCookiesAndSignIn()
                        }

                        Button("Open in Default Browser") {
                            store.openHomeInDefaultBrowser()
                        }

                        Divider()

                        Button("menu.about") {
                            showAbout = true
                        }

                        Divider()

                        Button("menu.quit") {
                            NSApplication.shared.terminate(nil)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundColor(.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("More")
                }
                .padding(.horizontal)
                .padding(.vertical, 10)

                Divider()

                WebViewWrapper(webView: store.webView)
                    .disabled(showAbout)
            }
            .background(Color(nsColor: .windowBackgroundColor))

            if showAbout {
                AboutView(
                    onDismiss: { showAbout = false }
                )
            }
        }
        .edgesIgnoringSafeArea(.horizontal)
    }

    private func toolbarButton(
        systemName: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .help(Text(verbatim: label))
        .accessibilityLabel(Text(verbatim: label))
    }
}

#Preview {
    ContentView(store: WebViewModel(
        url: URL(string: "https://home.google.com")!
    ))
}
