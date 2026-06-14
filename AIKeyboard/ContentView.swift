import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ChatSimulationView()
                .navigationTitle("智慧回覆")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink {
                            SettingsView()
                        } label: {
                            Image(systemName: "gearshape")
                        }
                    }
                }
        }
    }
}

#Preview {
    ContentView()
}
