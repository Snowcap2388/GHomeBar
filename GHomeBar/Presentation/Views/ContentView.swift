//
//  ContentView.swift
//  GHomeBar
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

                    Button { store.goBack() } label: {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(.borderless)
                    .disabled(!store.canGoBack)
                    .help("Back")

                    Button { store.goForward() } label: {
                        Image(systemName: "chevron.right")
                    }
                    .buttonStyle(.borderless)
                    .disabled(!store.canGoForward)
                    .help("Forward")

                    Button { store.reload() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("Reload")

                    Button { store.goHome() } label: {
                        Image(systemName: "house")
                    }
                    .buttonStyle(.borderless)
                    .help("Go to Google Home")

                    Menu {
                        Button("Go to Google Home") {
                            store.goHome()
                        }
                        Button("Sign In to Google…") {
                            store.goToSignIn()
                        }
                        Button("Reload") {
                            store.reload()
                        }

                        Divider()

                        Button("Reset Cookies & Sign In") {
                            store.resetCookiesAndSignIn()
                        }

                        Divider()

                        Button("menu.about") {
                            showAbout = true
                        }
                        Button("menu.quit") {
                            NSApplication.shared.terminate(nil)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 18))
                            .foregroundColor(.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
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
}

#Preview {
    ContentView(store: WebViewModel(
        url: URL(string: "https://home.google.com")!
    ))
}
