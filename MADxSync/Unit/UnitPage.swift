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
//  THE UNIT'S PAGE ASKS AND HANDS OVER FILES, AS IT DOES IN SAFARI (App 33).
//  The page asks before it does anything that matters ("ERASE ALL log files?",
//  "The valve will OPEN for 60 seconds"), warns ("Close the valve first.") and
//  asks for a name. A bare web view shows none of that and answers "Cancel"
//  for him, so those buttons did nothing. Now each one is a box on the iPad,
//  with the page's own words. And a file the unit hands over (Download logs,
//  the Job Sheet's picture and file) is saved by the iPad's own share sheet,
//  instead of being drawn on the screen. The file is the unit's, byte for
//  byte: the app does not read it or change it.
//  STILL ONLY THE UNIT'S OWN ADDRESS. A file the page made itself ("blob:")
//  is taken only as a download, and only when the unit's page made it. The
//  fob's and the relay module's update pages are at addresses of their own:
//  the app says they are done in Safari and offers to open it there.
//
//  Added Dec 24 2026. Boxes and files Dec 29 2026.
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
        view.uiDelegate = context.coordinator            // the page's own boxes: OK, OK / Cancel, a name to type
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

    /// Is this a file the unit's own page made in the browser (a Job Sheet picture, its map file)? Such a file
    /// has no address on the unit: it is "blob:" and then the address of the page that made it.
    static func isUnitsOwnFile(_ url: URL?, unit: String) -> Bool {
        guard let text = url?.absoluteString, text.hasPrefix("blob:") else { return false }
        return isUnits(URL(string: String(text.dropFirst(5))), unit: unit)
    }

    /// Does the unit mean this answer to be SAVED, not shown? It says so itself ("Content-Disposition:
    /// attachment"), as it does for the log file. Anything the web view cannot show is saved too.
    static func isFile(disposition: String?, canShow: Bool) -> Bool {
        if !canShow { return true }
        return (disposition ?? "").trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("attachment")
    }

    /// The name to save a file under: the name the unit gave it, with nothing in it but letters, digits, dot,
    /// dash and underscore (so it can never be a path), or a plain name if that leaves nothing.
    static func fileName(_ given: String) -> String {
        let ok = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-")
        let clean = String(given.map { ok.contains($0) ? $0 : "-" })
        let name = clean.trimmingCharacters(in: CharacterSet(charactersIn: ".-"))
        return name.isEmpty ? "MADx-file" : name
    }

    /// A page load that stopped because the answer was a FILE (it became a download), or because the app stopped
    /// it, is not the unit's page failing to open: the page he was on is still there.
    static func isNoTrouble(_ error: Error) -> Bool {
        let e = error as NSError
        return (e.domain == "WebKitErrorDomain" && e.code == 102) || (e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled)
    }

    /// Is this the update page of the unit's own fob or relay module? The unit's page sends him there from
    /// "Update relay module" and "Update fob": the same network as the unit, ending in .2 or .3, and "/update".
    /// The app does not open it (only the unit's own address is ever opened here); it says so and offers Safari.
    static func isPartsUpdate(_ url: URL?, unit: String) -> Bool {
        guard let url = url, let home = URL(string: unit), let host = url.host, let base = home.host else { return false }
        guard url.scheme == home.scheme, (url.port ?? 80) == (home.port ?? 80), url.path == "/update", url.query == nil else { return false }
        let mine = base.split(separator: ".").map(String.init), theirs = host.split(separator: ".").map(String.init)
        guard mine.count == 4, theirs.count == 4, Array(mine.prefix(3)) == Array(theirs.prefix(3)) else { return false }
        return theirs[3] == "2" || theirs[3] == "3"
    }

    static let partsWords = "The fob and the relay module are updated in Safari, not in the app.\n\nStay on the unit's Wi-Fi and tap Open Safari."

    static let fileTroubleWords = "The file did not finish. Nothing was saved. Try again."

    @MainActor
    final class Keeper: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        var owner: UnitWeb
        var again = 0
        private weak var view: WKWebView?
        private var files: [ObjectIdentifier: URL] = [:]      // each file on its way in, and where it is being put

        init(_ owner: UnitWeb) { self.owner = owner }

        func load(_ view: WKWebView) {
            guard let url = URL(string: owner.address + "/") else { return }
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.timeoutInterval = 10
            self.view = view
            view.load(request)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            let url = navigationAction.request.url
            if navigationAction.shouldPerformDownload {
                // The page's own "save this" link: the unit's address, or a file the unit's page made itself.
                return (UnitWeb.isUnits(url, unit: owner.address) || UnitWeb.isUnitsOwnFile(url, unit: owner.address)) ? .download : .cancel
            }
            if let url = url, UnitWeb.isPartsUpdate(url, unit: owner.address) { sayParts(url) }
            return UnitWeb.isUnits(url, unit: owner.address) ? .allow : .cancel
        }

        /// "Update relay module" or "Update fob": not opened here. Say where it is done, and offer to go there.
        private func sayParts(_ url: URL) {
            guard let host = top() else { return }
            let box = UIAlertController(title: nil, message: UnitWeb.partsWords, preferredStyle: .alert)
            box.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            box.addAction(UIAlertAction(title: "Open Safari", style: .default) { _ in UIApplication.shared.open(url) })
            host.present(box, animated: true)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            guard UnitWeb.isUnits(navigationResponse.response.url, unit: owner.address) else { return .cancel }
            let said = (navigationResponse.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
            return UnitWeb.isFile(disposition: said, canShow: navigationResponse.canShowMIMEType) ? .download : .allow
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        // MARK: A file from the unit

        /// Where the file is put while it comes in: a folder of its own, made new each time, so it never lands on
        /// an older file. Nothing is kept there: it is removed when the share sheet closes.
        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("unit-file-" + UUID().uuidString, isDirectory: true)
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return nil }
            let at = folder.appendingPathComponent(UnitWeb.fileName(suggestedFilename))
            files[ObjectIdentifier(download)] = at
            return at
        }

        func downloadDidFinish(_ download: WKDownload) {
            guard let at = files.removeValue(forKey: ObjectIdentifier(download)) else { return }
            guard let host = top(), let view = view else { forget(at); return }
            let sheet = UIActivityViewController(activityItems: [at], applicationActivities: nil)
            sheet.popoverPresentationController?.sourceView = view
            sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            sheet.popoverPresentationController?.permittedArrowDirections = []
            sheet.completionWithItemsHandler = { [weak self] _, _, _, _ in self?.forget(at) }
            host.present(sheet, animated: true)
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            if let at = files.removeValue(forKey: ObjectIdentifier(download)) { forget(at) }
            guard let host = top() else { return }
            let box = UIAlertController(title: nil, message: UnitWeb.fileTroubleWords, preferredStyle: .alert)
            box.addAction(UIAlertAction(title: "OK", style: .default))
            host.present(box, animated: true)
        }

        private func forget(_ at: URL) {
            try? FileManager.default.removeItem(at: at.deletingLastPathComponent())
        }

        // MARK: The page's own boxes

        /// The screen a box can be put on now, or nothing (then the page is answered "Cancel", as before).
        private func top() -> UIViewController? {
            var host = view?.window?.rootViewController
            while let next = host?.presentedViewController, !next.isBeingDismissed { host = next }
            return host
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
            guard let host = top() else { return }
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                let box = UIAlertController(title: nil, message: message, preferredStyle: .alert)
                box.addAction(UIAlertAction(title: "OK", style: .default) { _ in done.resume() })
                host.present(box, animated: true)
            }
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
            guard let host = top() else { return false }
            return await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                let box = UIAlertController(title: nil, message: message, preferredStyle: .alert)
                box.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in done.resume(returning: false) })
                box.addAction(UIAlertAction(title: "OK", style: .default) { _ in done.resume(returning: true) })
                host.present(box, animated: true)
            }
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo) async -> String? {
            guard let host = top() else { return nil }
            return await withCheckedContinuation { (done: CheckedContinuation<String?, Never>) in
                let box = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
                box.addTextField { $0.text = defaultText }
                box.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in done.resume(returning: nil) })
                box.addAction(UIAlertAction(title: "OK", style: .default) { [weak box] _ in done.resume(returning: box?.textFields?.first?.text ?? "") })
                host.present(box, animated: true)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            owner.trouble = ""
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if UnitWeb.isNoTrouble(error) { return }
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

    static let troubleWords = "The unit's page did not open. Check that \(Phone.here) is still on the unit's Wi-Fi."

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
