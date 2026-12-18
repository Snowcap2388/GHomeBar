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
                    Button { store.goBack() } label: {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(!store.canGoBack)
                    .help("Back")

                    Button { store.goForward() } label: {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(!store.canGoForward)
                    .help("Forward")

                    Button { store.reload() } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help("Reload")

                    Button { store.goHome() } label: {
                        Image(systemName: "house")
                    }
                    .help("Go to Google Home")

                    Text("GHomeBar")
                        .font(.headline)
                        .padding(.leading, 4)

                    Spacer()

                    Menu {
                        Button("Go to Google Home") { store.goHome() }
                        Button("Sign In to Google") { store.signIn() }
                        Button("Reset Cookies & Sign In") { store.resetCookiesAndSignIn() }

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
                    .fixedSize()
                }
                .buttonStyle(.borderless)
                .padding()

                Divider()
                WebViewWrapper(webView: store.webView).disabled(showAbout)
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