//
//  ContentView.swift
//  Hema Champs
//
//  Created by Adrien Michaud on 04/10/2025.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: TournamentStore

    var body: some View {
        Group {
            if store.dbPath == nil {
                StartupView()
            } else if !store.registrationClosed {
                RegistrationView()
            } else {
                TabView {
                    MainTournamentView()
                        .tabItem { Text("Board") }

                    MatchHistoryView()
                        .tabItem { Text("History") }

                    FencerStatsView()
                        .tabItem { Text("Stats") }
                }
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .task {
            await store.refresh()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(TournamentStore())
}
