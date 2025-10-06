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
                TabView(selection: $store.selectedTab) {
                    MainTournamentView()
                        .tabItem { Text("Board") }
                        .tag(TournamentStore.Tab.board)

                    MatchHistoryView()
                        .tabItem { Text("History") }
                        .tag(TournamentStore.Tab.history)

                    FencerStatsView()
                        .tabItem { Text("Stats") }
                        .tag(TournamentStore.Tab.stats)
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
