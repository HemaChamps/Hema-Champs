//
//  Hema_ChampsApp.swift
//  Hema Champs
//
//  Created by Adrien Michaud on 04/10/2025.
//

import SwiftUI

@main
struct Hema_ChampsApp: App {
    @StateObject private var store = TournamentStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Tournament…") {
                    store.presentCreateNewTournament = true
                }.keyboardShortcut("N")
            }
        }
    }
}
