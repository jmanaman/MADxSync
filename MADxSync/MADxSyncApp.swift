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
//  The screens and services the app had before (the office sign-in, the truck
//  picker, the tabs, the downloaded street map, service requests) are no longer
//  opened from anywhere. Their files are still in the project and are removed in
//  the next piece of work (App 4).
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
