//
//  UnitPage.swift
//  MADxSync
//
//  THE UNIT'S OWN PAGE, INSIDE THE APP.
//
//  The strip shows the unit's flow estimate (gallons and ounces), because a tech
//  needs those numbers during the day. When he taps that line, the unit's own
//  page opens here, full screen: the page the unit serves at its own address, as
//  it serves it to any browser. Resetting the estimate, the spray angle and
//  everything else on it are the UNIT'S OWN buttons.
//
//  THE APP ITSELF STILL SENDS NOTHING TO THE UNIT. It shows the unit's page; it
//  does not copy it, drive it or read anything out of it. So there is nothing
//  here to keep in step with the firmware.
//
//  While the page is open the app stops asking the unit its own questions (who
//  are you, any new rows): the unit answers one thing at a time, and the page
//  asks plenty. They start again when he goes back to the map.
//
//  Added Dec 24 2026.
//

import Foundation
import SwiftUI
import UIKit
import WebKit

/// The unit's page in a web view. Only ever the unit's own address: a link on the page that leads anywhere
/// else is not followed.
struct UnitWeb: UIViewRepresentable {
    let address: String
    @Binding var trouble: String
    let again: Int                      // goes up when he taps "Try again"

    func makeCoordinator() -> Keeper { Keeper(self) }

    func makeUIView(context: Context) -> WKWebView {
        let setup = WKWebViewConfiguration()
        setup.websiteDataStore = .nonPersistent()          // nothing of the unit's page is kept on the iPad
        let view = WKWebView(frame: .zero, configuration: setup)
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = false
        view.isOpaque = false
        view.backgroundColor = .black
        context.coordinator.load(view)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.owner = self
        if context.coordinator.again != again {
            context.coordinator.again = again
            context.coordinator.load(view)
        }
    }

    /// Is this an address of the unit itself?
    static func isUnits(_ url: URL?, unit: String) -> Bool {
        guard let url = url, let home = URL(string: unit) else { return false }
        return url.scheme == home.scheme && url.host == home.host && (url.port ?? 80) == (home.port ?? 80)
    }

    final class Keeper: NSObject, WKNavigationDelegate {
        var owner: UnitWeb
        var again = 0

        init(_ owner: UnitWeb) { self.owner = owner }

        func load(_ view: WKWebView) {
            guard let url = URL(string: owner.address + "/") else { return }
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.timeoutInterval = 10
            view.load(request)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            UnitWeb.isUnits(navigationAction.request.url, unit: owner.address) ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            owner.trouble = ""
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            owner.trouble = UnitPage.troubleWords
        }
    }
}

/// The whole screen: a bar to go back, and the unit's page under it.
struct UnitPage: View {
    let name: String
    let close: () -> Void
    @State private var trouble = ""
    @State private var again = 0

    static let troubleWords = "The unit's page did not open. Check that this iPad is still on the unit's Wi-Fi."

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: close) {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold))
                        Text("Back to the map").font(.system(size: 17, weight: .bold))
                    }
                    .foregroundColor(FieldLook.onGo)
                    .padding(.horizontal, 14).padding(.vertical, 9).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .accessibilityIdentifier("unit-page-back")
                Text(name).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1)
                Spacer()
                Text("The unit's own page").font(.system(size: 13)).foregroundColor(FieldLook.quiet)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(FieldLook.back)
            if !trouble.isEmpty {
                HStack(spacing: 12) {
                    Text(trouble).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad)
                    Spacer()
                    Button(action: { trouble = ""; again += 1 }) {
                        Text("Try again").font(.system(size: 15, weight: .bold)).foregroundColor(FieldLook.text)
                            .padding(.horizontal, 12).padding(.vertical, 7).overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(FieldLook.back)
            }
            UnitWeb(address: UnitLink.address, trouble: $trouble, again: again)
        }
        .background(Color.black.ignoresSafeArea())
        .accessibilityIdentifier("unit-page")
    }
}
