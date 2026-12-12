import SwiftUI

struct DashboardSettingsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme

    private var isPlus: Bool { services.plus.isUnlocked }

    var body: some View {
        Form {
            Section {
                ForEach(TodaySection.allCases) { section in
                    Toggle(section.title, isOn: visibilityBinding(section))
                }
            } header: {
                Text("Show on Today")
            } footer: {
                Text("Choose the sections that help you most. The date strip and score rings always stay at the top.")
            }

            Section {
                ForEach(Array(preferences.snapshot.todaySections.enumerated()), id: \.element) { index, section in
                    HStack {
                        Text(section.title)
                        Spacer()
                        Button {
                            shift(section, by: -1)
                        } label: {
                            Image(systemName: "arrow.up")
                        }
                        .disabled(!isPlus || index == 0)
                        .accessibilityLabel("Move \(section.title) up")
                        Button {
                            shift(section, by: 1)
                        } label: {
                            Image(systemName: "arrow.down")
                        }
                        .disabled(!isPlus || index == preferences.snapshot.todaySections.count - 1)
                        .accessibilityLabel("Move \(section.title) down")
                    }
                    .foregroundStyle(isPlus ? theme.primaryText : theme.secondaryText)
                }
            } header: {
                Text("Section order · Plus")
            } footer: {
                if !isPlus {
                    NavigationLink {
                        StoreView(feature: .dashboardOrder)
                    } label: {
                        Label("Unlock custom order and saved layouts", systemImage: "sparkles")
                    }
                } else {
                    Text("Your section order is saved on this iPhone.")
                }
            }

            Section {
                if isPlus {
                    Button("Save current order as My layout") {
                        preferences.update { snapshot in
                            let layout = DashboardLayout(name: "My layout", sections: snapshot.todaySections)
                            snapshot.dashboardLayouts.removeAll { $0.name == layout.name }
                            snapshot.dashboardLayouts.insert(layout, at: 0)
                        }
                        Haptics.commit()
                    }
                    ForEach(preferences.snapshot.dashboardLayouts) { layout in
                        Button {
                            preferences.update { $0.todaySections = layout.sections }
                            Haptics.commit()
                        } label: {
                            Label("Use \(layout.name)", systemImage: "square.grid.2x2")
                        }
                    }
                } else {
                    NavigationLink {
                        StoreView(feature: .savedLayouts)
                    } label: {
                        Label("Save dashboard layouts · Plus", systemImage: "lock.fill")
                    }
                }
            } header: {
                Text("Saved layouts · Plus")
            } footer: {
                if isPlus { Text("A saved layout keeps its section order and visibility on this iPhone.") }
            }
        }
        .navigationTitle("Today dashboard")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }

    private func visibilityBinding(_ section: TodaySection) -> Binding<Bool> {
        Binding(
            get: { preferences.snapshot.todaySections.contains(section) },
            set: { visible in
                preferences.update { snapshot in
                    var sections = snapshot.todaySections
                    if visible, !sections.contains(section) {
                        let preferredIndex = TodaySection.defaults.firstIndex(of: section) ?? sections.endIndex
                        let insertion = sections.firstIndex { (TodaySection.defaults.firstIndex(of: $0) ?? 0) > preferredIndex } ?? sections.endIndex
                        sections.insert(section, at: insertion)
                    } else if !visible {
                        sections.removeAll { $0 == section }
                    }
                    snapshot.todaySections = sections
                }
                Haptics.tick()
            }
        )
    }

    private func shift(_ section: TodaySection, by offset: Int) {
        preferences.update { snapshot in
            guard let index = snapshot.todaySections.firstIndex(of: section) else { return }
            let target = index + offset
            guard snapshot.todaySections.indices.contains(target) else { return }
            snapshot.todaySections.swapAt(index, target)
        }
        Haptics.tick()
    }
}
