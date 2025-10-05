//
//  Hema_ChampsApp.swift
//  Hema Champs
//
//  Created by Adrien Michaud on 04/10/2025.
//

import SwiftUI
#if os(macOS)
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
#endif

@main
struct Hema_ChampsApp: App {
    @StateObject private var store = TournamentStore()
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    #endif

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Tournament…") {
                    // Drop current session and return to StartupView
                    store.resetToStartup()
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}
