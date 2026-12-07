import SwiftUI

struct SettingsView: View {
    @Environment(\.park) private var park
    @Environment(\.dismiss) private var dismiss
    @AppStorage("park") private var parkRaw = Park.fenway.rawValue
    @AppStorage("dataSaver") private var dataSaver = false
    @AppStorage("disabledLeagues") private var disabledRaw = ""

    private var groups: [String] {
        var seen: [String] = []
        for l in Catalog.all where !seen.contains(l.group) { seen.append(l.group) }
        return seen
    }

    private func binding(for league: League) -> Binding<Bool> {
        Binding(
            get: { !DisabledLeagues.set(from: disabledRaw).contains(league.id) },
            set: { on in
                var s = DisabledLeagues.set(from: disabledRaw)
                if on { s.remove(league.id) } else { s.insert(league.id) }
                disabledRaw = DisabledLeagues.raw(from: s)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Scoreboard") {
                    Picker("Look", selection: $parkRaw) {
                        ForEach(Park.allCases) { p in Text("\(p.title) · \(p.place)").tag(p.rawValue) }
                    }
                    Toggle("Save data (refresh live games every 2 min)", isOn: $dataSaver)
                }
                ForEach(groups, id: \.self) { group in
                    Section(group) {
                        ForEach(Catalog.all.filter { $0.group == group }) { league in
                            Toggle(league.title, isOn: binding(for: league))
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(.green)
    }
}
