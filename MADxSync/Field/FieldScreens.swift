//
//  FieldScreens.swift
//  MADxSync
//
//  WHAT A TECH SEES (App 3): sign in, his name and his units, and the map.
//
//  The words are the field page's own words (the Hub's field.html and
//  js/fieldPage.js), so a tech who has used the field page on his phone reads
//  the same thing here.
//
//  The map is to LOOK at. There are no taps to mark a source, no chat and no flags
//  on these screens yet. Tapping a line of the spray count opens its answer screen
//  over the map (App 6, Field/AnswerScreens.swift). Under the map is the strip for the unit in
//  reach and its log (App 4, Unit/UnitStrip.swift).
//
//  Added Dec 23 2026 with App 3.
//

import Foundation
import SwiftUI
import UIKit

/// The colours of these screens: the field page's own (the Hub's css/field.css).
enum FieldLook {
    static let back = Color(red: 0x1a / 255, green: 0x1a / 255, blue: 0x2e / 255)
    static let panel = Color(red: 0x0f / 255, green: 0x10 / 255, blue: 0x20 / 255)
    static let line = Color(red: 0x4b / 255, green: 0x55 / 255, blue: 0x63 / 255)
    static let text = Color(red: 0xf3 / 255, green: 0xf4 / 255, blue: 0xf6 / 255)
    static let quiet = Color(red: 0x9c / 255, green: 0xa3 / 255, blue: 0xaf / 255)
    static let go = Color(red: 0, green: 0xd9 / 255, blue: 1)
    static let onGo = Color(red: 0x04 / 255, green: 0x2c / 255, blue: 0x53 / 255)
    static let on = Color(red: 0, green: 1, blue: 0x88 / 255)
    static let bad = Color(red: 1, green: 0x6b / 255, blue: 0x6b / 255)
    static let practice = Color(red: 0xb9 / 255, green: 0x1c / 255, blue: 0x1c / 255)
}

/// The mark every screen wears when this copy of the app talks to the practice Hub.
struct PracticeMark: View {
    var body: some View {
        if HubChoice.isPractice {
            Text(HubChoice.practiceWords)
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(FieldLook.practice)
                .accessibilityIdentifier("practice-mark")
        }
    }
}

/// The first screen of the app: the sign-in, or the map.
struct FieldGate: View {
    @StateObject private var store = FieldStore()
    @StateObject private var units = UnitStore()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 0) {
            PracticeMark()
            Group {
                if store.stage == .signIn {
                    FieldSignIn(store: store)
                } else {
                    FieldMapScreen(store: store, units: units)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(FieldLook.back.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onChange(of: phase) { _, now in
            if now == .active { Task { await store.cameBack() } }
        }
    }
}

// MARK: - Sign in

struct FieldSignIn: View {
    @ObservedObject var store: FieldStore
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("MADx Field").font(.system(size: 26, weight: .bold)).foregroundColor(FieldLook.text)
                Text("Sign in once. \(Phone.hereCap) stays signed in.").font(.system(size: 16)).foregroundColor(FieldLook.quiet)
                Text("Email").font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text).padding(.top, 8)
                TextField("", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .modifier(FieldBox())
                    .accessibilityIdentifier("signin-email")
                Text("Password").font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text)
                SecureField("", text: $password)
                    .textContentType(.password)
                    .modifier(FieldBox())
                    .accessibilityIdentifier("signin-password")
                Button(action: { Task { await signIn() } }) {
                    Text(store.signingIn ? "Signing in\u{2026}" : "Sign in").modifier(GoButton())
                }
                .disabled(store.signingIn)
                .accessibilityIdentifier("signin-btn")
                if !store.signInError.isEmpty {
                    Text(store.signInError).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.bad)
                        .accessibilityIdentifier("signin-error")
                }
            }
            .padding(24)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
        }
    }

    private func signIn() async {
        let typed = password
        await store.signIn(email: email, password: typed)
        if store.stage == .map { password = "" }
    }
}

struct FieldBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 18))
            .foregroundColor(FieldLook.text)
            .padding(.horizontal, 12).padding(.vertical, 12)
            .background(FieldLook.panel)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct GoButton: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 18, weight: .bold))
            .foregroundColor(FieldLook.onGo)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(FieldLook.go)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - The map screen

struct FieldMapScreen: View {
    @ObservedObject var store: FieldStore
    @ObservedObject var units: UnitStore
    @State private var toMe = 0
    @State private var dayAddFor: DotDayItem?        // ... and the one he is adding a product to (App 29b)
    @State private var dayEdit: DotDayItem?          // the day page: the piece of work whose card is open to change (App 29)
    @State private var dayOverAsk = false            // "Start this day over?" is being asked (App 29g)
    @State private var dayFixNext: DaySaveGap?       // ... and the one with no amount he tapped on the save screen: its card opens next (App 29f)
    @State private var following = true              // the map is following the truck (Field/Follow.swift)
    @State private var zoom = 0.0
    @State private var signOutArmed = false
    @State private var sheet: AnswerSheet?
    @State private var finishing = false             // "Finish my taps" is open (Field/FinishScreens.swift)
    @State private var finishSaid: [String: Bool] = [:]          // ... what he has chosen in it so far
    @State private var finishBoxes: [String: [DrainRow]] = [:]   // ... and what he has put in each day's box
    @State private var overTaps: [LeftTap]?          // a day's drains he is looking over on the map ("See them on the map")
    @State private var overOnMap = 0                 // ... how many of them are on this iPad's map
    @State private var fit: MapFit?                  // ... and where the map is to go to show them
    @State private var placing = false               // he is putting a larvae or pupae mark: the pin is on the map (Field/Spots.swift)
    @State private var placeSaid = ""                // ... what went wrong, if it was not kept
    @State private var spotOpen: String?             // the larvae or pupae mark whose card is open
    @State private var flagStep: FlagStep?           // he is dropping a flag (Field/FlagScreens.swift)
    @State private var flagAt: [Double]?             // ... where, once he has fixed the place: lat, lon
    @State private var flagOpen: String?             // the flag whose card is open
    @State private var addStep: AddStep?             // he is adding a source (Field/AddScreens.swift)
    @State private var addDraft = AddDraft()         // ... what he has put on the map of it so far
    @State private var pendingOpen: String?          // the waiting source whose card is open
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var dayFolded = false             // on a phone: the Day Page's panel is folded to one line and Save (Field/Phone.swift)
    @State private var signOutAsk = false            // on a phone: "Sign out of the Hub?" is being asked
    @State private var pictureNoteGone = false       // he put away the line about the background picture; it is back the next time signal is lost (Field/NoMap.swift)

    /// Is this screen laid out as a phone's (Field/Phone.swift)? An iPad at its full width is not.
    private var phone: Bool { Phone.isPhone(idiom: UIDevice.current.userInterfaceIdiom, compact: widthClass == .compact) }

    var body: some View {
        VStack(spacing: 0) {
            top
            ZStack(alignment: .bottom) {
                SourceMap(picture: store.picture, drawn: store.drawn, picked: $store.picked, toMe: toMe, swaths: mapSwaths, lookAt: lookAt, ticked: tickedLetters, onMark: { letter in tapMark(letter) }, onZoom: { now in
                    // (Only told when it crosses a whole step: the hint is all that reads it.)
                    if Int(now.rounded(.down)) != Int(zoom.rounded(.down)) { zoom = now }
                }, onHere: { place in store.here = place }, fit: fit,
                   spots: mapSpots, bubbles: store.bubbles, outlines: mapOutlines, draft: addDraft,
                   onSpot: { id in
                       // One of his larvae or pupae marks: its card, with the one thing he can do with it.
                       guard overTaps == nil, !placing, flagStep == nil, addStep == nil else { return }
                       store.picked = nil
                       sheet = nil
                       spotOpen = nil; flagOpen = nil; pendingOpen = nil
                       // (A flag and a waiting source are drawn as a letter on a stem too; the map says which by the front of its id.)
                       if id.hasPrefix(Flags.mapPrefix) { flagOpen = String(id.dropFirst(Flags.mapPrefix.count)) }
                       else if id.hasPrefix(Adds.mapPrefix) { pendingOpen = String(id.dropFirst(Adds.mapPrefix.count)) }
                       else { spotOpen = id }
                   },
                   onMiddle: { at in store.middle = at },
                   held: mapHeld,
                   onFollow: { now in if following != now { following = now } })
                .overlay { if placing || flagStep == .place || addStep == .place { placePin } }
                .overlay(alignment: .top) { noMapNotice }
                VStack(spacing: 8) {
                    if !store.trouble.isEmpty {
                        Text(store.trouble).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                            .padding(10).background(FieldLook.practice).clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    if let left = store.left, !left.isEmpty, !store.showUnits, overTaps == nil {
                        // His taps nothing has answered: one button, to the list where each is finished with one press.
                        FinishButton(count: left.count, late: left.contains { Finish.isLate($0, now: Date()) },
                                     open: { store.picked = nil; sheet = nil; finishing = true })
                    }
                    if !store.tapsWords.isEmpty {
                        // Marks still on this iPad (Field/Taps.swift). In red after a day, or if the Hub would not take one.
                        Text(store.tapsWords).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(store.tapsLate ? FieldLook.practice : FieldLook.back.opacity(0.9)).clipShape(Capsule())
                            .accessibilityIdentifier("taps-waiting")
                    }
                    HStack(alignment: .bottom) {
                        if !hint.isEmpty {
                            Text(hint).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(FieldLook.back.opacity(0.9)).clipShape(Capsule())
                                .accessibilityIdentifier("hint")
                        }
                        Spacer()
                        // The map's tools, and the way back to where he is. On a phone they stand one over the other.
                        if phone {
                            VStack(alignment: .trailing, spacing: 8) {
                                if toolsShown { toolButtons }
                                meButton
                            }
                        } else {
                            if toolsShown { toolButtons }
                            meButton
                        }
                    }
                    .padding(.horizontal, 12)
                    bottomPanel
                }
                .padding(.bottom, 10)
            }
            // The unit in reach, its log, and the logs waiting to be sent (Unit/UnitStrip.swift).
            UnitStrip(units: units, mine: store.myUnits ?? [], facts: stripFacts, dotWork: store.dotWaiting > 0 ? DotWork.waitingLine(store.dotWaiting, name: store.dotName) : DotWork.line(DotWork.line(store.dotOffer, name: store.dotName), unsaved: store.dayUnsaved && !store.dayUnsavedTruck),
                      dotCheck: store.dotWaiting > 0 ? "" : DotWork.checkWords(store.dotOffer?.unit.isEmpty == false ? (store.dotOffer?.unit ?? "") : store.dotName),
                      // The day page: his day on one map. (App 30a: it is the only way to check a DOT's work now.)
                      checkDot: { if store.openDay() { store.picked = nil; sheet = nil } },
                      truckNote: store.dayUnsavedTruck ? DotWork.dayUnsavedWords : "",
                      // (App 31c) A truck's sprays are checked on its day page: the only way since the list review came out.
                      answer: { if store.openTruckDay() { store.picked = nil; sheet = nil } },
                      change: { store.picked = nil; sheet = (sheet == .answered ? nil : .answered) },
                      openPage: { units.pageOpen = true },
                      phone: phone, dayOpen: store.dotDay != nil || store.dayResult != nil)
        }
        // A phone: the Day Page's panel opens when he taps a number, and a day opened afresh is not folded.
        .onChange(of: store.dotDayPicked) { _, now in if !now.isEmpty { dayFolded = false } }
        .onChange(of: store.dotDay == nil) { _, closed in if closed { dayFolded = false } }
        // A phone: his name and his units are a screen of their own (it scrolls, and the keyboard cannot shut him out).
        // The first time, before he has said who he is, it cannot be put away unanswered.
        .sheet(isPresented: Binding(get: { phone && store.showUnits }, set: { if !$0 { store.showUnits = false } })) {
            FieldUnitsSheet(store: store, phone: true)
                .presentationDetents([.large])
                .interactiveDismissDisabled(store.myUnits == nil || store.myName.isEmpty)
        }
        // Signal is back: the line about the background picture is shown again the next time it is lost.
        .onChange(of: store.reach == .ok) { _, ok in if ok { pictureNoteGone = false } }
        .alert(Phone.signOutAsk, isPresented: $signOutAsk) {
            Button(Phone.signOutWords, role: .destructive) { store.signOut() }
            Button(Phone.signOutNo, role: .cancel) { }
        }
        .onAppear { units.start(); count() }
        .onDisappear { units.stop() }
        // More of the unit's rows were read (or another unit is in reach): count its sprays again.
        // The unit's own page, over everything, until he goes back to the map.
        .fullScreenCover(isPresented: $units.pageOpen) {
            UnitPage(name: units.unit?.name ?? "", close: { units.pageOpen = false })
        }
        .sheet(isPresented: $finishing) {
            FinishSheet(store: store, said: $finishSaid, boxes: $finishBoxes,
                        seeOnMap: { drains in
                            // The list is put away; the map shows that day's drains and goes to them.
                            finishing = false
                            sheet = nil
                            let places = store.lookOver(Finish.overList(drains, finishSaid))
                            overOnMap = places.count
                            overTaps = drains
                            fit = MapFit(n: (fit?.n ?? 0) + 1, lats: places.map { $0.latitude }, lons: places.map { $0.longitude })
                        },
                        // (Closed: what he chose and did not save is let go, as on the field page. What he typed in a day's box is kept.)
                        close: { finishing = false; finishSaid = [:] })
        }
        // While he looks over a day's drains, a tap on the map is about them: one of that day's drains is taken out
        // or put back, and a tap on anything else does nothing.
        .onChange(of: store.picked) { _, n in
            guard let n = n else { return }
            // Putting a larvae or pupae mark: a tap on the map opens nothing. Otherwise a source was tapped: a mark's card closes.
            if placing || flagStep != nil || addStep != nil { store.picked = nil; return }
            spotOpen = nil
            flagOpen = nil
            pendingOpen = nil
            guard let drains = overTaps else { return }
            if let tapped = store.source(n) {
                finishSaid = Finish.flip(finishSaid, drains, kind: tapped.kind, source: tapped.id)
                store.lookOver(Finish.overList(drains, finishSaid))
            }
            store.picked = nil
        }
        .onChange(of: units.watchedRows) { _, _ in count() }
        // The Hub took a log: ask it at once what it makes of his answers (Field/HubReview.swift).
        .onChange(of: units.delivered) { _, _ in Task { await store.logDelivered() } }
        // The Hub took a DOT's log: ask it for that DOT's work. And once when the map opens.
        .onChange(of: units.dotDelivered) { _, _ in Task { await store.askDot(units.lastDot) } }
        .task { await store.askDot(units.lastDot) }
        .sheet(item: $dayAddFor) { item in
            DayAddSheet(item: item, products: (store.dotDay?.products ?? []).filter { (item.left ?? []).contains($0.id) },
                        amount: { store.dotAmount($0) },
                        done: { added in store.dayAdd(item.id, added); dayAddFor = nil },
                        cancel: { dayAddFor = nil },
                        add: DotAdded(product: "", typed: "", unit: item.unit ?? "", method: ""))
                .presentationDetents([.medium, .large])
        }
        // THE SAVE SCREEN (App 29f). A treatment with no amount he taps there: this screen closes, and then that piece
        // of work's card opens to type it (one sheet at a time: the second is opened when the first has gone).
        .sheet(isPresented: Binding(get: { store.daySave != nil }, set: { if !$0 { store.daySaveClose() } }),
               onDismiss: { if let next = dayFixNext { dayFixNext = nil; store.dayGo(next.id); dayEdit = store.dotDay?.items.first { $0.id == next.id && $0.truck != true } } }) {
            if let day = store.daySave {
                DaySaveSheet(day: day, name: !store.dayName.isEmpty ? store.dayName : store.dotOffer?.unit.isEmpty == false ? (store.dotOffer?.unit ?? "") : store.dotName, saving: store.dotSaving,
                             save: { Task { if await store.saveDay(truck: truckReach) { await units.takeLog() } } },       // (App 31b) Save sends: a truck's log goes with his answers
                             fix: { gap in dayFixNext = gap; store.daySaveClose() },
                             back: { store.daySaveClose() })
                    .presentationDetents([.large])
            }
        }
        .sheet(item: $dayEdit) { item in
            DayEditSheet(item: item, products: store.dotDay?.products ?? [], methods: store.dotDay?.methods ?? [],
                         amount: { store.dotAmount($0) },
                         done: { fix in store.dayChange(item.id, to: fix); dayEdit = nil },
                         mistake: { store.dayMistake(item.id, true); dayEdit = nil },
                         cancel: { dayEdit = nil },
                         fix: store.dayFix(item))
                .presentationDetents([.medium, .large])
        }
        // And every ten seconds while the map is up, in case there is something to send or a try failed.
        // (Nothing is asked of the Hub unless there is a reason: HubRound.due.)
        .task {
            while !Task.isCancelled {
                await store.roundIfDue()
                await store.dotSendDue(units.lastDot)
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
    }

    // MARK: - Larvae and pupae marks, and a day's drains on the map (kept out of `body`, which is long enough)

    /// WHEN THERE IS NO MAP (App 37; Field/NoMap.swift): what is missing, said in plain words over the top of the map.
    /// (Not while he is placing something: the pin has the map then.)
    @ViewBuilder private var noMapNotice: some View {
        if !(placing || flagStep != nil || addStep != nil) {
            switch NoMap.state(sources: store.picture?.sources.count, reach: store.reach, noteGone: pictureNoteGone) {
            case .none:
                EmptyView()
            case .noSources(let hubDown):
                VStack(alignment: .leading, spacing: 10) {
                    Text(NoMap.noSourcesTitle).font(.system(size: 19, weight: .bold)).foregroundColor(noMapAmber)
                    Text(NoMap.noSourcesWhy(hubDown: hubDown)).font(.system(size: 15)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                    (Text(NoMap.noSourcesSafe).font(.system(size: 15, weight: .bold)) + Text(NoMap.noSourcesSafeMore).font(.system(size: 15)))
                        .foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                    Text(NoMap.noSourcesThen).font(.system(size: 15)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
                    Button(action: { Task { await store.refresh() } }) {
                        Text(NoMap.againWords).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo)
                            .frame(maxWidth: .infinity, minHeight: 48).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .accessibilityIdentifier("no-map-again")
                }
                .padding(16).frame(maxWidth: 520, alignment: .leading)
                .background(FieldLook.back.opacity(0.97)).clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(noMapAmber, lineWidth: 2))
                .padding(.horizontal, 12).padding(.top, 24)
                .accessibilityIdentifier("no-map-sources")
            case .pictureAsSeen:
                // (It can be put away: he has read it. It is back the next time signal is lost.)
                noMapLine(Text(NoMap.asSeenLead).font(.system(size: 14, weight: .bold)).foregroundColor(noMapAmber)
                          + Text(NoMap.asSeenRest).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.text),
                          close: { pictureNoteGone = true })
                    .accessibilityIdentifier("no-map-picture")
            case .emptyDistrict:
                noMapLine(Text(NoMap.emptyWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.text), close: nil)
                    .accessibilityIdentifier("no-map-empty")
            }
        }
    }
    private var noMapAmber: Color { Color(red: 0xf5 / 255, green: 0x9e / 255, blue: 0x0b / 255) }
    /// One quiet line over the top of the map. With no `close` it takes no taps: the map under it is still his.
    private func noMapLine(_ words: Text, close: (() -> Void)?) -> some View {
        HStack(alignment: .top, spacing: 8) {
            words.fixedSize(horizontal: false, vertical: true)
            if let close = close {
                Spacer(minLength: 0)
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundColor(FieldLook.text).frame(width: 36, height: 36)
                }
                .accessibilityLabel(NoMap.putAwayWords)
                .accessibilityIdentifier("no-map-close")
            }
        }
        .padding(.leading, 12).padding(.trailing, close == nil ? 12 : 4).padding(.vertical, close == nil ? 9 : 4).frame(maxWidth: 560, alignment: .leading)
        .background(FieldLook.back.opacity(0.94)).clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 10).padding(.top, 10)
        .allowsHitTesting(close != nil)
    }

    /// What stands at the foot of the map: a strip, a card or a panel, one at a time. (A piece of its own, out of
    /// `body`: see dayOpen.)
    @ViewBuilder private var bottomPanel: some View {
        if let drains = overTaps {
            overStrip(drains)
        } else if placing {
            placeStrip
        } else if toolOpen {
            toolPanel
        } else if let spot = store.spots.first(where: { $0.id == spotOpen }) {
            spotCard(spot)
        } else if store.showUnits && !phone {
            FieldUnitsSheet(store: store)
        } else if sheet == .answered && !store.answers.isEmpty {
            AnsweredSheet(store: store, close: { sheet = nil })
        } else if !store.card.isEmpty {
            if phone {
                // (A phone: the card is as tall as what is on it, up to half the screen. Past that it scrolls.)
                ScrollView { sourceCard }
                    .frame(maxHeight: UIScreen.main.bounds.height * Phone.cardShare)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                sourceCard
            }
        }
    }

    /// A source's card.
    private var sourceCard: some View {
        SourceCard(lines: store.card, history: store.history, tap: store.pickedTap, who: store.tapWho,
                   mark: { what in store.mark(what) }, back: { tap in store.takeBack(tap) },
                   chat: store.chatCard, say: { words in store.say(chat: words) }, clear: { line in await store.clear(chat: line) },
                   close: { store.picked = nil })
            .id(store.picked)          // another source: its card starts closed to marking
    }

    /// Are the map's tools shown? Not on the day page (it is his day, not the map's tools), and not while he is
    /// using one of them. On a phone they also step aside while any card is open, so the map keeps its room.
    private var toolsShown: Bool {
        guard overTaps == nil && !placing && flagStep == nil && addStep == nil && !store.showUnits && store.dotDay == nil && store.dayResult == nil else { return false }
        if phone && (store.picked != nil || spotOpen != nil || sheet != nil || toolOpen) { return false }
        return true
    }

    @ViewBuilder private var toolButtons: some View {
        toolButton(Adds.buttonWords, id: "add") { store.picked = nil; sheet = nil; spotOpen = nil; flagOpen = nil; pendingOpen = nil; addDraft = AddDraft(); addStep = .place }
        toolButton(Flags.buttonWords, id: "flag") { store.picked = nil; sheet = nil; spotOpen = nil; flagOpen = nil; pendingOpen = nil; flagAt = nil; flagStep = .place }
        // He found larvae or pupae and has no DOT in his hand: a mark, anywhere on the map.
        toolButton(Spots.buttonWords, id: "mark") { store.picked = nil; sheet = nil; spotOpen = nil; flagOpen = nil; pendingOpen = nil; placeSaid = ""; placing = true }
    }

    private var meButton: some View {
        Button(action: { following = true; toMe += 1 }) {
            // Filled: the map is following him. Hollow: he dragged it away, and one tap brings it back.
            Image(systemName: following ? "location.fill" : "location").font(.system(size: 22, weight: .bold))
                .foregroundColor(following ? FieldLook.onGo : FieldLook.go)
                .frame(width: 54, height: 54).background(following ? FieldLook.go : FieldLook.back.opacity(0.95)).clipShape(Circle())
                .overlay(Circle().stroke(FieldLook.go, lineWidth: following ? 0 : 2))
        }
        .accessibilityLabel(following ? Follow.onWords : Follow.offWords)
        .accessibilityIdentifier("to-me")
    }

    /// The map does not follow the truck while he is placing something on it (the pin is the middle of the map),
    /// while a card is open on a thing he tapped, or while the map is showing him what a question is about.
    /// It follows again by itself when that is over (Field/Follow.swift).
    private var mapHeld: Bool {
        placing || flagStep != nil || addStep != nil || sheet != nil || lookAt != nil || overTaps != nil
            || store.picked != nil || spotOpen != nil || flagOpen != nil || pendingOpen != nil
    }

    /// The swaths on the map: today's. While he is answering, also every spray he can be asked about or can change,
    /// whatever day it is from, so he sees what he is asked about (Field/Day.swift).
    /// Can the truck whose day is open hand its log over now? Only if it is the unit in reach, with its valve closed.
    private var truckReach: TruckDay.Reach {
        guard let unit = units.unit, !unit.dot, !store.dayTruckSerial.isEmpty, unit.serial == store.dayTruckSerial else { return .away }
        return units.valveOpen ? .valveOpen : .sending
    }
    private var mapSwaths: [MapSwath] {
        // A truck's day page (App 31a): that day's sprays and no others, drawn over the page.
        if let onPage = store.dayTruckSwaths { return onPage }
        // Today's; and while he looks at what he has answered, those sprays too, whatever day they are from.
        return Day.swaths(store.tally.swaths, now: Date(), asking: sheet != nil ? Set(store.answers.map { $0.start }) : [])
    }

    /// The letters on stems: his larvae and pupae marks, the district's flags, and the flag he is putting down.
    private var mapSpots: [MapSpot] {
        var all = store.spots.map { MapSpot(id: $0.id, lat: $0.lat, lon: $0.lon, letter: Spots.letters[$0.kind] ?? "", color: Spots.colors[$0.kind] ?? "", sent: $0.sent) }
        for flag in store.flags ?? [] {
            all.append(MapSpot(id: Flags.mapPrefix + flag.id, lat: flag.lat, lon: flag.lon, letter: Flags.letter, color: Flags.color, sent: true))
        }
        // (His own, still on this iPad: dashed until the Hub has it.)
        for flag in store.flagsWaiting {
            all.append(MapSpot(id: Flags.mapPrefix + flag.id, lat: flag.lat, lon: flag.lon, letter: Flags.letter, color: Flags.color, sent: false))
        }
        // The sources waiting for the office: a grey "+", at the point or a shape's first corner. His own, still here: dashed.
        for one in store.pending ?? [] {
            if let foot = Adds.foot(one) { all.append(MapSpot(id: Adds.mapPrefix + one.id, lat: foot.lat, lon: foot.lon, letter: Adds.letter, color: Adds.color, sent: true)) }
        }
        for own in store.addsWaiting {
            if let foot = Adds.foot(Adds.asHub(own)) { all.append(MapSpot(id: Adds.mapPrefix + own.id, lat: foot.lat, lon: foot.lon, letter: Adds.letter, color: Adds.color, sent: false)) }
        }
        // (The place is fixed and the words are being typed: it is drawn where it will be.)
        if flagStep == .words, let at = flagAt, at.count == 2 {
            all.append(MapSpot(id: Flags.mapPrefix + "new", lat: at[0], lon: at[1], letter: Flags.letter, color: Flags.color, sent: false))
        }
        return all
    }

    /// Is he adding a source or dropping a flag, or is the card of a waiting source or a flag open?
    private var toolOpen: Bool {
        store.dayResult != nil || store.dotLook != nil || addStep != nil || flagStep != nil || store.pendingSource(pendingOpen) != nil || store.flag(flagOpen) != nil
    }

    /// THE DAY PAGE's panel (Apps 26 and 27): the day and its counts in one line, and the card of the piece of work
    /// he tapped: what it was, where it stands, and what he can do with it. Kept short: the map is the page.
    /// ON A PHONE (App 34) the panel has a handle: a tap or a pull folds it to one line and Save, so the map is nearly
    /// the whole screen, and opens it again. It never folds by itself; it opens when he taps a number.
    @ViewBuilder private func dayPanel(_ page: DotDayPage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if phone { dayHandle }
            if phone && dayFolded { dayFoldedRow(page) } else { dayOpen(page) }
        }
        .padding(.horizontal, 12).padding(.bottom, 12).padding(.top, phone ? 4 : 12).frame(maxWidth: 860, alignment: .leading)
        .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, phone ? 6 : 12)
    }

    private var dayHandle: some View {
        Button(action: { dayFolded.toggle() }) {
            HStack(spacing: 8) {
                Capsule().fill(FieldLook.quiet).frame(width: 44, height: 5)
                Image(systemName: dayFolded ? "chevron.up" : "chevron.down").font(.system(size: 12, weight: .bold)).foregroundColor(FieldLook.quiet)
            }
            .frame(maxWidth: .infinity, minHeight: 26).contentShape(Rectangle())
        }
        .simultaneousGesture(DragGesture(minimumDistance: 12).onEnded { pull in
            if pull.translation.height > 12 { dayFolded = true } else if pull.translation.height < -12 { dayFolded = false }
        })
        .accessibilityLabel(dayFolded ? Phone.openWords : Phone.foldWords)
        .accessibilityIdentifier("day-handle")
    }

    /// The panel folded: the day, what is still his to sort, Save and Close.
    private func dayFoldedRow(_ page: DotDayPage) -> some View {
        let counts = store.dayCounts ?? page.counts
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DotWork.dayTitle(page)).font(.system(size: 14, weight: .bold)).foregroundColor(FieldLook.text).lineLimit(1).minimumScaleFactor(0.7)
                if !Phone.sortWords(counts).isEmpty {
                    Text(Phone.sortWords(counts)).font(.system(size: 14, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color))).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Button(action: { store.daySaveOpen() }) {
                Text(store.dotSaving ? DotWork.savingWords : Phone.saveWords).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo)
                    .padding(.horizontal, 18).frame(minHeight: 50).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .disabled(store.dotSaving)
            .accessibilityIdentifier("day-save")
            Button(action: { store.dotHideMap() }) {
                Text(DotWork.dayCloseWords).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 14).frame(minHeight: 50).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityIdentifier("day-close")
        }
        .accessibilityIdentifier("day-folded")
    }

    /// The panel, open. EACH PART IS A PIECE OF ITS OWN (App 34c), and the card is handed over with its kind put away
    /// (AnyView). As one piece, the kind of this screen was nested so deep that working it out ran the phone out
    /// of room and the app stopped dead when the Day Page opened. Keep the pieces small: do not join them again.
    private func dayOpen(_ page: DotDayPage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // (App 29h) THE PANEL IS WIDE AND LOW, so the map keeps its room: the title and the counts share a row, the days
            // share a row, and a card's buttons sit side by side.
            // (App 29i) Every row here WRAPS (FlowRow): side by side on an iPad, and on a phone what does not fit goes
            // to the next line at its full size.
            dayHead(page)
            dayDays(page)
            daySlots(page)
            dayMiddle
            daySaveRow(page)
            dayOverRow(page)
        }
    }

    /// The day and its counts.
    private func dayHead(_ page: DotDayPage) -> some View {
        FlowRow(spacing: 14, lineSpacing: 4) {
            Text(DotWork.dayTitle(page)).font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text).lineLimit(1).minimumScaleFactor(0.7)
            ForEach(DotWork.dayCounts(store.dayCounts ?? page.counts)) { count in
                HStack(spacing: 6) {
                    Circle().fill(Color(uiColor: HubColor.ui(count.state.color))).frame(width: 14, height: 14)
                    Text(count.words).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .accessibilityIdentifier("day-counts")
    }

    /// The days he can open, when there is more than one.
    @ViewBuilder private func dayDays(_ page: DotDayPage) -> some View {
        if page.days.count > 1 {
            if phone {
                // (A phone: the days are ONE row he slides sideways, however many there are.)
                Text(DotWork.dayManyWords(page)).font(.system(size: 14, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color)))
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("day-many")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(page.days) { day in dayTab(day, on: day.key == page.key) } }
                }
            } else {
                FlowRow(spacing: 8, lineSpacing: 6) {
                    Text(DotWork.dayManyWords(page)).font(.system(size: 15, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color))).lineLimit(2).minimumScaleFactor(0.8)
                        .frame(minHeight: 40).accessibilityIdentifier("day-many")
                    ForEach(page.days) { day in dayTab(day, on: day.key == page.key) }
                }
            }
        }
    }

    /// What is missing before the day can be saved: a slot with no product named, and what the page says of it.
    @ViewBuilder private func daySlots(_ page: DotDayPage) -> some View {
        // A slot the DOT used that day with no product yet: he names it here, once, for all the work in it.
        ForEach(page.unnamed ?? []) { slot in
            Menu {
                ForEach(page.products ?? []) { product in Button(product.name) { store.dayName(slot: slot.key, product: product.id) } }
            } label: {
                Text(DotWork.daySlotWords(slot)).font(.system(size: 15, weight: .bold)).foregroundColor(FieldLook.bad)
                    .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.bad, lineWidth: 1.5))
            }
            .accessibilityIdentifier("day-slot-" + slot.key)
        }
        if !DotWork.dayMissing(page).isEmpty {
            Text(DotWork.dayMissing(page)).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("day-missing")
        }
    }

    /// The card of the piece of work he tapped, or what to do to get one.
    @ViewBuilder private var dayMiddle: some View {
        if !store.dotAllSaid.isEmpty {
            Text(store.dotAllSaid).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true)
        } else if let item = store.dayItem {
            AnyView(dayCard(item))
        } else {
            Text(DotWork.dayHint).font(.system(size: 15)).foregroundColor(FieldLook.quiet)
        }
    }

    /// Save and Close.
    private func daySaveRow(_ page: DotDayPage) -> some View {
        HStack(spacing: 10) {
            // THE SAVE BUTTON SAYS WHAT HE IS SIGNING: "Save: 20 on a source, 9 not on a source".
            // (App 29f) It opens the save screen: the day's totals, and a loud warning for a treatment with no amount.
            Button(action: { store.daySaveOpen() }) {
                Text(store.dotSaving ? DotWork.savingWords : DotWork.daySaveWords(store.dayCounts ?? page.counts))
                    .font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.onGo).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                    .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .disabled(store.dotSaving)
            .accessibilityIdentifier("day-save")
            Button(action: { store.dotHideMap() }) {
                Text(DotWork.dayCloseWords).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 20).frame(minHeight: 52).overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityIdentifier("day-close")
        }
    }

    private func dayOverRow(_ page: DotDayPage) -> some View {
        FlowRow(spacing: 24, lineSpacing: 0) {
            // "START THIS DAY OVER" (App 29g): only when something of his is on this day. It asks first.
            if store.dayHasMine {
                Button(action: { dayOverAsk = true }) {
                    Text(DotWork.dayOverWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad).underline().frame(minHeight: 32)
                }
                .accessibilityIdentifier("day-over")
                .alert(DotWork.dayOverTitle(page), isPresented: $dayOverAsk) {
                    Button(DotWork.dayOverYes, role: .destructive) { store.dayStartOver() }
                    Button(DotWork.dayOverNo, role: .cancel) { }
                } message: { Text(DotWork.dayOverText) }
            }
        }
    }

    /// One day of the page's days: the one open is bright.
    private func dayTab(_ day: DotDayTab, on: Bool) -> some View {
        Button(action: { store.openDayTab(day.key) }) {
            Text(day.label + " \u{00B7} \(day.count)").font(.system(size: 15, weight: .bold))
                .foregroundColor(on ? FieldLook.onGo : FieldLook.text).lineLimit(1)
                .padding(.horizontal, 12).frame(minHeight: 40)
                .background(on ? FieldLook.go : Color.clear).clipShape(Capsule())
                .overlay(Capsule().stroke(FieldLook.line, lineWidth: on ? 0 : 1))
        }
        .accessibilityIdentifier("day-tab-" + day.key)
    }

    /// The piece of work he tapped: what it was, where it stands, and what he can do with it.
    @ViewBuilder private func dayCard(_ item: DotDayItem) -> some View {
        let now = DotWork.dayNow(item, store.dayPlaced)
        let did = store.dayPlaced[item.id]
        VStack(alignment: .leading, spacing: 6) {
            Text(DotWork.numbered(item.n, item.line)).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true)
            // What it says, and on the same line what to do next. (The hint only when there IS a source to tap. A breadcrumb
            //  the DOT was not told the kind of has none yet: its card asks which it was, and nothing else, until he says.)
            (Text(DotWork.daySays(item, store.dayPlaced)).font(.system(size: 15)).foregroundColor(FieldLook.text)
             + Text(now.state == .pick && DotWork.dayCanPlace(item) ? "  " + DotWork.dayTapSourceWords : "").font(.system(size: 15, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color))))
                .fixedSize(horizontal: false, vertical: true)
            if DotWork.dayUnsaid(item) {
                Text(DotWork.dayWhichWords).font(.system(size: 16, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color)))
                FlowRow {
                    dayButton(DotWork.daySourceWords, id: "day-kind-source", on: true) { store.dayKind(item.id, "source") }
                    dayButton(DotWork.dayRouteWords, id: "day-kind-route", on: true) { store.dayKind(item.id, "route") }
                }
            }
            FlowRow {
                if now.state == .pick && !DotWork.dayUnsaid(item) { dayButton(DotWork.dayNotOnWords, id: "day-not-on") { store.dayNotOnSource() } }
                if now.state == .on { dayButton(DotWork.dayTakeOffWords, id: "day-take-off") { store.dayTakeOff() } }
                if did != nil && now.state != .mistake { dayButton(DotWork.dayUndoWords, id: "day-undo") { store.dayUndo() } }
                // Its product, amount and method, or a mistake (App 29). An observed press has none of the three.
                if now.state == .mistake {
                    dayButton(DotWork.dayNotMistakeWords, id: "day-not-mistake") { store.dayMistake(item.id, false) }
                } else if item.usesProduct == true {
                    dayButton(DotWork.dayChangeWords, id: "day-change") { dayEdit = item }
                } else if item.truck != true {            // (a truck's spray is never a "mistake": it is on a source or it is not)
                    dayButton(DotWork.mistakeWords, id: "day-mistake") { store.dayMistake(item.id, true) }
                }
                if now.state != .mistake { dayMoreButtons(item, now.state) }
            }
            if now.state != .mistake { dayMore(item, now.state) }
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(uiColor: HubColor.ui(now.state.color)), lineWidth: 2))
        .accessibilityIdentifier("day-picked")
    }
    private func dayButton(_ words: String, id: String, on: Bool = false, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: 15, weight: .bold)).foregroundColor(on ? FieldLook.onGo : FieldLook.text).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 12).frame(minHeight: 44).background(on ? FieldLook.go : Color.clear).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: on ? 0 : 1))
        }
        .accessibilityIdentifier(id)
    }

    /// More of the card's buttons, on the same row as the first ones (App 29b, 29h): more than one source, and a product to add.
    @ViewBuilder private func dayMoreButtons(_ item: DotDayItem, _ state: DotWork.DayState) -> some View {
        let touched = DotWork.dayTouched(item)
        let onNow = DotWork.daySources(item, store.dayPlaced)
        // ONE PIECE OF WORK MAY BE ON MORE THAN ONE SOURCE: a path walked along three, and all three treated.
        if state == .pick && touched.count > 1 {
            dayButton(DotWork.dayAllWords(touched.count), id: "day-all") { store.dayAllTouched() }
        }
        // (Only while a source that is LIT for it is still free: for a truck's spray, the ones it touched. App 31a4.)
        if state == .on && DotWork.dayOffered(item, store.dayPlaced).contains(where: { !onNow.contains($0.id) }) {
            if store.dayAdding {
                Text(DotWork.dayAnotherHint).font(.system(size: 15, weight: .bold)).foregroundColor(Color(uiColor: HubColor.ui(DotWork.DayState.pick.color))).lineLimit(1).frame(minHeight: 44)
            } else {
                dayButton(DotWork.dayAnotherWords, id: "day-another") { store.dayAddAnother() }
            }
        }
        if item.usesProduct == true && item.full != true && !(item.left ?? []).isEmpty {
            dayButton("+ " + DotWork.dayAddProductWords, id: "day-add-product") { dayAddFor = item }
        }
    }

    /// The rest of the card, on rows of its own (App 29b): a breadcrumb's kind and its storm drains, and the products he added.
    @ViewBuilder private func dayMore(_ item: DotDayItem, _ state: DotWork.DayState) -> some View {
        // A breadcrumb: a source or a route, and his one answer for the storm drains on its path, on one row.
        if item.crumb == true && !DotWork.dayUnsaid(item) {       // (not said yet: the card's top asks, with both buttons bright)
            FlowRow {
                dayButton(DotWork.daySourceWords, id: "day-kind-source", on: item.kindNow == "source") { store.dayKind(item.id, "source") }
                dayButton(DotWork.dayRouteWords, id: "day-kind-route", on: item.kindNow == "route") { store.dayKind(item.id, "route") }
                if item.kindNow == "source", let drains = item.drains, drains > 0 {
                    Text(DotWork.dayDrainWords(drains)).font(.system(size: 15)).foregroundColor(FieldLook.text).lineLimit(1).frame(minHeight: 44).padding(.leading, 8)
                    dayButton(DotWork.dayDrainsYes, id: "day-drains-yes", on: item.drainsSaid == true) { store.dayDrains(item.id, item.drainsSaid == true ? nil : true) }
                    dayButton(DotWork.dayDrainsNo, id: "day-drains-no", on: item.drainsSaid == false) { store.dayDrains(item.id, item.drainsSaid == false ? nil : false) }
                }
            }
        }
        // The products he added to it, beside its own.
        ForEach(item.added ?? [], id: \.product) { one in
            FlowRow {
                Text("+ " + one.name + " " + one.amount).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1).frame(minHeight: 44)
                dayButton(DotWork.takeOffWords, id: "day-product-off-" + one.product) { store.dayTakeOffProduct(item.id, one.product) }
            }
        }
    }

    /// How saving a day went, until he taps Done.
    @ViewBuilder private func dayResultPanel(_ result: DotResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(result.words).font(.system(size: 20, weight: .bold)).foregroundColor(result.good ? FieldLook.on : FieldLook.text).fixedSize(horizontal: false, vertical: true)
            if !result.small.isEmpty { Text(result.small).font(.system(size: 16)).foregroundColor(FieldLook.text).fixedSize(horizontal: false, vertical: true) }
            if !result.refused.isEmpty { Text(result.refused).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).fixedSize(horizontal: false, vertical: true) }
            Button(action: { Task { await store.dayFinish(units.lastDot) } }) {
                Text(DotWork.dayDoneWords).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                    .frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .accessibilityIdentifier("day-done")
        }
        .padding(14).frame(maxWidth: 520, alignment: .leading)
        .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 12)
        .accessibilityIdentifier("day-result")
    }

    @ViewBuilder private var toolPanel: some View {
        // (Each with its kind put away: see dayOpen.)
        if let result = store.dayResult {
            AnyView(dayResultPanel(result))
        } else if let page = store.dotDay {
            AnyView(dayPanel(page))
        } else if addStep != nil {
            AddFlow(store: store, step: $addStep, draft: $addDraft)
        } else if flagStep != nil {
            FlagFlow(store: store, step: $flagStep, at: $flagAt)
        } else if let open = store.pendingSource(pendingOpen) {
            PendingCard(source: open.source, word: Adds.word(open.source.kind, store.kindWords), mine: open.mine, refused: open.refused,
                        remove: { store.removeAdd(open.source.id); pendingOpen = nil }, close: { pendingOpen = nil })
        } else if let open = store.flag(flagOpen) {
            FlagCard(flag: open.flag, waiting: open.waiting, refused: open.refused,
                     remove: { store.removeFlag(open.flag.id); flagOpen = nil }, close: { flagOpen = nil })
        }
    }

    /// The outlines of the ditches and fields waiting for the office, and of his own still on this iPad.
    private var mapOutlines: [MapOutline] {
        func outline(_ p: HubPending, sent: Bool) -> MapOutline? {
            guard p.points.count >= 2 else { return nil }
            return MapOutline(id: p.id, lats: p.points.map { $0.first ?? 0 }, lons: p.points.map { $0.last ?? 0 }, closed: p.kind == "polygon", sent: sent)
        }
        return (store.pending ?? []).compactMap { outline($0, sent: true) } + store.addsWaiting.compactMap { outline(Adds.asHub($0), sent: false) }
    }

    private func toolButton(_ words: String, id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(words).font(.system(size: phone ? 15 : 16, weight: .bold)).foregroundColor(FieldLook.text)
                .padding(.horizontal, phone ? 14 : 16).frame(height: phone ? 46 : 54)
                .background(FieldLook.back.opacity(0.95)).clipShape(Capsule())
                .overlay(Capsule().stroke(FieldLook.line, lineWidth: 1))
        }
        .accessibilityIdentifier(id)
    }

    /// Putting a larvae or pupae mark: the pin stands still in the middle and he moves the map under it.
    private var placePin: some View {
        GeometryReader { box in
            VStack(spacing: 0) {
                Circle().fill(FieldLook.practice).frame(width: 22, height: 22).overlay(Circle().stroke(Color.white, lineWidth: 3))
                Rectangle().fill(Color.white).frame(width: 4, height: 26).overlay(Rectangle().stroke(Color.black, lineWidth: 1))
            }
            // (48 points tall, and its foot is on the middle of the map.)
            .position(x: box.size.width / 2, y: box.size.height / 2 - 24)
        }
        .allowsHitTesting(false)
        .accessibilityIdentifier("place-pin")
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(14).frame(maxWidth: 520, alignment: .leading)
            .background(FieldLook.back).clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
            .padding(.horizontal, 12)
    }

    /// A day's drains, by themselves: a tap on one takes it out of the answer, or puts it back.
    private func overStrip(_ drains: [LeftTap]) -> some View {
        panel {
            VStack(alignment: .leading, spacing: 10) {
                Text(Finish.overWords(drains, finishSaid, onMap: overOnMap)).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("over-text")
                Button(action: { overTaps = nil; store.lookOver(nil); finishing = true }) {
                    Text(Finish.backWords).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                        .frame(maxWidth: .infinity, minHeight: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityIdentifier("over-back")
            }
        }
    }

    /// WHERE, and WHAT, on one low strip: the map is his.
    private var placeStrip: some View {
        panel {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Text(Spots.howWords).font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(action: { placing = false }) {
                        Text("Cancel").font(.system(size: 17, weight: .semibold)).foregroundColor(FieldLook.go).frame(height: 44)
                    }
                    .accessibilityIdentifier("mark-cancel")
                }
                HStack(spacing: 10) {
                    placeButton("larvae")
                    placeButton("pupae")
                }
                if !placeSaid.isEmpty {
                    Text(placeSaid).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).accessibilityIdentifier("mark-said")
                }
            }
        }
    }

    private func placeButton(_ kind: String) -> some View {
        Button(action: { if store.addSpot(kind) { placing = false } else { placeSaid = Spots.notKeptWords } }) {
            Text(Spots.words[kind] ?? kind).font(.system(size: 22, weight: .heavy)).foregroundColor(Color(white: 0.08))
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(Color(uiColor: HubColor.ui(Spots.colors[kind] ?? ""))).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .accessibilityIdentifier("mark-" + kind)
    }

    /// One of his larvae or pupae marks: what it is, when, and the one thing he can do with it.
    private func spotCard(_ spot: FieldSpot) -> some View {
        panel {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Spots.words[spot.kind] ?? spot.kind).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
                        .accessibilityIdentifier("mark-name")
                    Text(Spots.cardWords(spot, now: Date())).font(.system(size: 15)).foregroundColor(FieldLook.text)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("mark-when")
                    Text(Spots.noteWords).font(.system(size: 13)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                    Button(action: { store.takeBack(spot: spot); spotOpen = nil }) {
                        Text(Spots.backWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                            .padding(.horizontal, 18).frame(height: 44)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
                    }
                    .accessibilityIdentifier("mark-back")
                }
                Spacer(minLength: 0)
                Button(action: { spotOpen = nil }) {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text).frame(width: 40, height: 40)
                }
                .accessibilityLabel("Close")
            }
        }
    }


    /// While one spray is asked about by itself, the map moves to it and shows each source in the question with
    /// its letter: the same letter and colour as its row on the answer screen.
    private var lookAt: MapLook? {
        if store.showUnits { return nil }
        if let dot = store.dotLook { return dot }
        return nil
    }

    /// Everything the strip is told (Unit/UnitStrip.swift decides what to show from it).
    private var stripFacts: StripFacts {
        let open = store.toAnswer
        // (An answer still waiting on "What was it at?" is among what is to answer, not among the answered.)
        let answered = store.answers.count - store.answersHeld
        var facts = StripFacts()
        facts.toAnswer = open.clean.count + open.mixed.count + open.none.count
        facts.names = UnitStrip.names(open.cleanNames)
        facts.answered = answered
        facts.needLog = store.answersNeedLog
        facts.toGo = answered - store.answersNeedLog
        facts.noSource = open.noSource
        facts.asksNow = open.asks
        facts.unitName = units.watched?.name ?? units.unit?.name ?? ""
        // (The steps are about the truck's sprays: a DOT in reach is not that truck in reach.)
        facts.dot = units.unit?.dot ?? false
        facts.inReach = units.unit != nil && !facts.dot
        facts.reachName = units.unit?.name ?? ""
        facts.valveOpen = units.valveOpen
        facts.taking = units.taking
        facts.sending = units.sending
        facts.waitingLogs = units.waiting.count
        facts.waitingWhy = units.waiting.first(where: { !$0.said.isEmpty })?.said ?? ""
        facts.hasNew = UnitStrip.hasNew(newestSprayMs: store.tally.swaths.compactMap { Answers.ms($0.start) }.max(), lastTaken: units.lastTaken)
        // (A new day is a clean map and a clean strip: yesterday's finished sprays are not "All done" today.)
        facts.anySprays = store.tally.swaths.contains { Day.isToday($0.start, now: Date()) }
        facts.hubSaid = store.hubSaid
        facts.sendWait = store.sendWait
        facts.sendAt = { if case .until(let at, _) = store.sendWait { return FieldStore.timeText(at, now: Date()) }; return "" }()
        facts.trouble = units.said
        facts.troubleIsBad = units.saidColor == "red"
        facts.troubleIsGood = units.saidColor == "green"
        return facts
    }

    /// He tapped a letter on the map while "What was it at?" is open: the same as tapping its row.
    private func tapMark(_ letter: String) {
        if store.dotDay != nil { store.dayTap(letter) }                              // the day page: a number, to see what it was
    }

    /// The letters ticked for the spray on the screen, for the map to ring.
    private var tickedLetters: Set<String> {
        store.dotDay != nil && !store.dotDayPicked.isEmpty ? [store.dotDayPicked] : []
    }

    @ViewBuilder private var top: some View { if phone { phoneTop } else { wideTop } }

    /// A phone's top bar: one line. His units and Sign out are in the menu at its end; signing out asks first.
    private var phoneTop: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(store.picture?.district ?? "").font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).lineLimit(1)
                    .accessibilityIdentifier("district")
                Text(store.statusWords).font(.system(size: 13)).foregroundColor(store.reach == .ok || store.reach == .loading ? FieldLook.quiet : FieldLook.bad).lineLimit(1)
                    .accessibilityIdentifier("status")
            }
            Spacer(minLength: 4)
            Menu {
                if store.myUnits != nil {
                    Button(Phone.unitsWords(store.myUnitsWords)) { store.picked = nil; store.showUnits = true }
                }
                Button(Phone.signOutWords, role: .destructive) { signOutAsk = true }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text)
                    .frame(width: 44, height: 36).overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityLabel(Phone.menuWords)
            .accessibilityIdentifier("phone-menu")
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(FieldLook.back)
    }

    private var wideTop: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.picture?.district ?? "").font(.system(size: 17, weight: .bold)).foregroundColor(FieldLook.text)
                    .accessibilityIdentifier("district")
                Text(store.statusWords).font(.system(size: 14)).foregroundColor(store.reach == .ok || store.reach == .loading ? FieldLook.quiet : FieldLook.bad)
                    .accessibilityIdentifier("status")
            }
            Spacer()
            if store.myUnits != nil {
                Button(action: { store.picked = nil; store.showUnits = true }) {
                    HStack(spacing: 6) {
                        Text(store.myUnitsWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.text).lineLimit(1)
                        Text("change").font(.system(size: 14)).underline().foregroundColor(FieldLook.go)
                    }
                }
                .accessibilityIdentifier("units-change")
            }
            Button(action: signOutTap) {
                Text(signOutArmed ? "Tap again to sign out" : "Sign out").font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityIdentifier("signout")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(FieldLook.back)
    }

    /// Hand the watched unit's rows to the Hub's own review file to be counted (FieldStore.count).
    private func count() {
        guard let unit = units.watched else { return }
        store.count(texts: units.watchedTexts(), serial: unit.serial, name: unit.name)
    }

    /// Points are only drawn close in. Say so while some are not, in the district's own words.
    private var hint: String {
        guard let p = store.picture else { return "" }
        let hidden = ["ps", "sd"].filter { kind in
            zoom < (p.showFrom[kind] ?? 0) && p.sources.contains(where: { $0.kind == kind })
        }
        let words = hidden.map { (p.many[$0] ?? "").lowercased() }.filter { !$0.isEmpty }
        return words.isEmpty ? "" : "Zoom in to see " + words.joined(separator: " and ")
    }

    /// Signing out takes two taps, four seconds apart at most, as on the field page.
    private func signOutTap() {
        if signOutArmed { signOutArmed = false; store.signOut(); return }
        signOutArmed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { signOutArmed = false }
    }
}

// MARK: - His name and his units

struct FieldUnitsSheet: View {
    @ObservedObject var store: FieldStore
    @State private var name = ""
    @State private var picked: Set<String> = []
    @State private var none = false
    @State private var said = ""
    var phone = false                     // a phone: this is a screen of its own that scrolls (Field/Phone.swift)
    @FocusState private var typing: Bool  // the keyboard is up for his name

    /// ON A PHONE (App 34b) this is a screen of its own, and it scrolls: with the keyboard up for his name, the list
    /// of units used to be squeezed to nothing, and Done could not be reached. The keyboard goes away when he taps
    /// its "done" key, a unit, or Done, or pulls the screen down.
    var body: some View {
        if phone {
            ScrollView { form.padding(16) }
                .scrollDismissesKeyboard(.interactively)
                .background(FieldLook.back.ignoresSafeArea())
                .onAppear(perform: fill)
        } else {
            form
                .padding(16)
                .frame(maxWidth: 520)
                .background(FieldLook.back)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
                .padding(.horizontal, 12)
                .onAppear(perform: fill)
        }
    }

    /// What he chose before, if anything.
    private func fill() {
        name = store.myName
        picked = Set(store.myUnits ?? [])
        none = store.myUnits != nil && (store.myUnits ?? []).isEmpty
    }

    /// The units to pick from, and "No unit today".
    private var unitRows: some View {
        VStack(spacing: 6) {
            ForEach(store.units) { unit in
                row(unit.name, unit.kindWord, on: picked.contains(unit.serial)) {
                    if picked.contains(unit.serial) { picked.remove(unit.serial) } else { picked.insert(unit.serial) }
                    none = false; said = ""; typing = false
                }
            }
            row(FieldStore.noUnit, "", on: none) {
                none.toggle()
                if none { picked.removeAll() }
                said = ""; typing = false
            }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your name").font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
            TextField("First and last name", text: $name)
                .textContentType(.name)
                .autocorrectionDisabled(true)
                .focused($typing)
                .submitLabel(.done)
                .onSubmit { typing = false }
                .modifier(FieldBox())
                .accessibilityIdentifier("units-name")
            Text("Typed once. It goes with what you mark, so the office and your own list know it is yours.")
                .font(.system(size: 13)).foregroundColor(FieldLook.quiet)
            Text("Which units are yours today?").font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text).padding(.top, 6)
            if store.units.isEmpty {
                Text(store.unitsAnswered ? "The office has not added any units yet." : "The list of units has not loaded. Get signal and open this again.")
                    .font(.system(size: 15)).foregroundColor(FieldLook.quiet)
            }
            // (A phone's screen scrolls as a whole. An iPad's panel is over the map: its list scrolls, and is never
            //  squeezed to nothing by the keyboard.)
            if phone { unitRows } else { ScrollView { unitRows }.frame(minHeight: 110, maxHeight: 260) }
            Text(Phone.unitsKeptWords).font(.system(size: 13)).foregroundColor(FieldLook.quiet)
            if !said.isEmpty {
                Text(said).font(.system(size: 15, weight: .semibold)).foregroundColor(FieldLook.bad).accessibilityIdentifier("units-said")
            }
            Button(action: done) { Text("Done").modifier(GoButton()) }.accessibilityIdentifier("units-done")
            if store.myUnits != nil && !store.myName.isEmpty {
                Button(action: { store.showUnits = false }) {
                    Text("Cancel").font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .accessibilityIdentifier("units-cancel")
            }
        }
    }

    private func row(_ title: String, _ kind: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack {
                Text(title).font(.system(size: 17, weight: .semibold))
                Spacer()
                Text(kind).font(.system(size: 14))
            }
            .foregroundColor(on ? FieldLook.on : FieldLook.text)
            .padding(.horizontal, 12).padding(.vertical, 12)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(on ? FieldLook.on : FieldLook.line, lineWidth: on ? 2 : 1))
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func done() {
        typing = false
        said = store.saveUnits(name: name, serials: picked, none: none) ?? ""
    }
}

// MARK: - The card for a tapped source

struct SourceCard: View {
    let lines: [CardLine]
    let history: HistoryCard              // its treatments, a day at a time: the Hub's own card (Field/History.swift)
    let tap: FieldTap?                    // the mark standing on this source, if he made one
    let who: String                       // who is marking: his name and his units
    let mark: (String) -> Bool            // he said Treated or Observed. False: it was not kept
    let back: (FieldTap) -> Void          // he took his mark back
    let chat: (lines: [ShownChat], note: String)      // the chat on this source (Field/Chat.swift)
    let say: (String) -> Bool             // he sent a chat line. False: it was not kept
    let clear: (ShownChat) async -> Bool  // he cleared a chat line. False: not cleared
    let close: () -> Void
    @State private var marking = false    // he tapped "Mark it": the two buttons are showing
    @State private var notKept = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                // Its treatments stand straight under "Last" (under the state, for a source never treated), as on the field page.
                let after = lines.contains { $0.cls == "last" } ? "last" : "state"
                ForEach(lines) { line in
                    row(line)
                    if line.cls == after && !history.isEmpty { HistoryPanel(card: history) }
                }
                markBox
                // LAST on the card: what the techs wrote to one another about it.
                ChatBox(lines: chat.lines, note: chat.note, say: say, clear: clear)
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.text).frame(width: 40, height: 40)
            }
            .accessibilityLabel("Close")
        }
        .padding(14)
        .frame(maxWidth: 520, alignment: .leading)
        .background(FieldLook.back)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FieldLook.line, lineWidth: 1))
        .padding(.horizontal, 12)
        .accessibilityIdentifier("card")
    }

    /// Marking the source (Field/Taps.swift). The card is what the source is, so this is ONE plain line at its end,
    /// "Mark it", until he taps it. Then the two buttons. Once marked: what he said, and Take back.
    @ViewBuilder
    private var markBox: some View {
        if let tap = tap {
            Text(Taps.line(tap, now: Date())).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                .padding(.top, 8).accessibilityIdentifier("tap-line")
            Button(action: { back(tap) }) {
                Text(Taps.backWords).font(.system(size: 16, weight: .semibold)).foregroundColor(FieldLook.text)
                    .padding(.horizontal, 18).frame(height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(FieldLook.line, lineWidth: 1))
            }
            .accessibilityIdentifier("tap-back")
        } else if !marking {
            Button(action: { marking = true }) {
                Text(Taps.markWords).font(.system(size: 16, weight: .semibold)).underline().foregroundColor(FieldLook.go)
                    .frame(height: 44, alignment: .leading)
            }
            .accessibilityIdentifier("tap-open")
        } else {
            Text(who).font(.system(size: 14)).foregroundColor(FieldLook.quiet).padding(.top, 8).accessibilityIdentifier("tap-who")
            HStack(spacing: 10) {
                sayButton("treated")
                sayButton("observed")
            }
            if notKept {
                Text(Taps.notKeptWords).font(.system(size: 14, weight: .semibold)).foregroundColor(FieldLook.bad)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(Taps.noteWords).font(.system(size: 13)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// One of the two big buttons. The card closes itself the moment he says which.
    private func sayButton(_ what: String) -> some View {
        Button(action: { if !mark(what) { notKept = true } }) {
            Text(Taps.words[what] ?? what).font(.system(size: 18, weight: .bold)).foregroundColor(FieldLook.onGo)
                .frame(maxWidth: .infinity).frame(height: 52).background(FieldLook.go).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityIdentifier("tap-" + what)
    }

    /// "Location: north gate", with the first word bold.
    static func labelled(_ line: CardLine) -> AttributedString {
        var label = AttributedString(line.label + ": ")
        label.font = .system(size: 15, weight: .bold)
        var words = AttributedString(line.text)
        words.font = .system(size: 15)
        label.append(words)
        return label
    }

    @ViewBuilder
    private func row(_ line: CardLine) -> some View {
        if line.cls == "name" {
            Text(line.text).font(.system(size: 20, weight: .bold)).foregroundColor(FieldLook.text)
        } else if line.cls == "state" {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2).fill(Color(uiColor: HubColor.ui(line.color))).frame(width: 6, height: 22)
                Text(line.text).font(.system(size: 16, weight: .bold)).foregroundColor(FieldLook.text)
            }
        } else if !line.label.isEmpty {
            Text(SourceCard.labelled(line)).foregroundColor(FieldLook.text)
        } else {
            Text(line.text).font(.system(size: 15)).foregroundColor(line.cls == "sub" || line.cls == "facts" ? FieldLook.quiet : FieldLook.text)
        }
    }
}

// MARK: - The source's treatments, a day at a time (Field/History.swift)

/// The Hub's own card, drawn from the model the Hub's own file made: the app chooses no word and no order here, only
/// how each kind of part looks. Every amount is bright green, every problem amber and bold, the rest quiet.
/// Every day starts shut, with its amounts in its heading; a tap on a day opens it.
struct HistoryPanel: View {
    let card: HistoryCard
    @State private var open: Set<String> = []

    static let amount = Color(red: 0x39 / 255, green: 1, blue: 0x14 / 255)
    static let warn = Color(red: 1, green: 0xa7 / 255, blue: 0x26 / 255)
    static let treatment = Color(red: 0x4c / 255, green: 0xaf / 255, blue: 0x50 / 255)

    /// One row's parts, side by side with one space between them, each in its own look.
    /// The same words with spaces that a line cannot break at.
    static func unbroken(_ words: String) -> String { words.replacingOccurrences(of: " ", with: "\u{00A0}") }

    static func words(_ spans: [HistorySpan], kind: String) -> AttributedString {
        var out = AttributedString()
        for (i, span) in spans.enumerated() {
            // (An amount is never broken across two lines: "7.82" at the end of one and "oz" at the start of the next.)
            var part = AttributedString((i == 0 ? "" : " ") + (span.r == "amount" ? HistoryPanel.unbroken(span.t) : span.t))
            switch span.r {
            case "amount": part.font = .system(size: 18, weight: .bold); part.foregroundColor = amount
            case "warn": part.font = .system(size: 15, weight: .bold); part.foregroundColor = warn
            case "strong": part.font = .system(size: 15, weight: .bold); part.foregroundColor = FieldLook.text
            case "kind": part.font = .system(size: 15, weight: .bold); part.foregroundColor = kind == "observed" ? warn : treatment
            case "quiet": part.font = .system(size: 14); part.foregroundColor = FieldLook.quiet
            default: part.font = .system(size: 15); part.foregroundColor = FieldLook.text
            }
            out.append(part)
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !card.note.isEmpty {
                Text(card.note).font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("history-note")
            }
            ForEach(card.days) { day in
                dayView(day)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FieldLook.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityIdentifier("history")
    }

    @ViewBuilder
    private func rows(_ rows: [HistoryRow], kind: String) -> some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            Text(HistoryPanel.words(row.spans, kind: kind)).fixedSize(horizontal: false, vertical: true)
                .shadow(color: row.spans.contains { $0.r == "amount" } ? HistoryPanel.amount.opacity(0.45) : .clear, radius: 4)
                .padding(.leading, row.inset ? 10 : 0)
        }
    }

    private func quiet(_ text: String, inset: Bool) -> some View {
        Text(text).font(.system(size: 14)).foregroundColor(FieldLook.quiet).fixedSize(horizontal: false, vertical: true).padding(.leading, inset ? 10 : 0)
    }

    private func dayView(_ day: HistoryDay) -> some View {
        let isOpen = open.contains(day.day)
        return VStack(alignment: .leading, spacing: 3) {
            Button(action: { if isOpen { open.remove(day.day) } else { open.insert(day.day) } }) {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right").font(.system(size: 12, weight: .bold)).foregroundColor(FieldLook.quiet).padding(.top, 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(HistoryPanel.words(day.head, kind: day.kind)).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        rows(day.total, kind: day.kind)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history-day-" + day.day)
            if isOpen {
                ForEach(Array(day.units.enumerated()), id: \.offset) { _, unit in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(HistoryPanel.words(unit.head, kind: day.kind)).fixedSize(horizontal: false, vertical: true)
                        rows(unit.rows, kind: day.kind)
                        ForEach(Array(unit.each.enumerated()), id: \.offset) { _, line in quiet(line, inset: true) }
                        ForEach(Array((unit.more + unit.notes).enumerated()), id: \.offset) { _, line in quiet(line, inset: false) }
                    }
                    .padding(.leading, 18).padding(.top, 3)
                }
            }
        }
        .padding(.vertical, 3)
    }
}
