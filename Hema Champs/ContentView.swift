//
//  ContentView.swift
//  Hema Champs
//
//  Created by Adrien Michaud on 04/10/2025.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: TournamentStore

    // Keep TabView selection in local view state to avoid publishing during view updates.
    @State private var tabSelection: TournamentStore.Tab = .board

    var body: some View {
        Group {
            if store.dbPath == nil {
                StartupView()
            } else if !store.registrationClosed {
                RegistrationView()
            } else {
                TabView(selection: $tabSelection) {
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
                // Keep local selection in sync if someone (e.g., LeaderboardView) changes the store.
                .onChange(of: store.selectedTab) { _, newValue in
                    if tabSelection != newValue {
                        tabSelection = newValue
                    }
                }
                // Mirror user tab changes back to the store, deferred to next run loop.
                .onChange(of: tabSelection) { _, newValue in
                    if store.selectedTab != newValue {
                        Task { @MainActor in
                            store.selectedTab = newValue
                        }
                    }
                }
                // Initialize the local selection when the TabView appears.
                .onAppear {
                    tabSelection = store.selectedTab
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
