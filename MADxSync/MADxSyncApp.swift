//
//  MADxSyncApp.swift
//  MADxSync
//
//  Where the app starts.
//
//  Since App 3 (Dec 23 2026) the app opens on the new screens (Field/): sign in
//  with the district's field login, name and units, and the district's sources on
//  the map. Field/FieldGate decides which of them is showing.
//
//  THE OLD SCREENS ARE GONE (App 38, Dec 30 2026). The office sign-in, the truck
//  picker, the tabs, the old map screen, the downloaded street map and the old sync
//  were opened from nowhere and have been removed. What is kept from before:
//    - Services/SupabaseConfig.swift: the app uses it.
//    - The Service Request and Source Finder plumbing, and what it needs to build.
//      Nothing opens it today. It is kept ON PURPOSE, ready to be given a screen on
//      the new map if the district turns those on in the Hub. See PARKED.md at the
//      top of the project before removing any of it.
//
//  Started with -ruleCheck (the tick box in the scheme, off unless ticked) the
//  app shows the rule check instead (Rules/RuleProofView.swift). A tech never
//  sees it.
//

import Foundation
import SwiftUI

@main
struct MADxSyncApp: App {
    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-ruleCheck") {
                RuleProofView()
            } else {
                FieldGate()
            }
        }
    }
}
