import SwiftUI
import ProjectGoKit

struct ProgressCalendarView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var selected: CalendarDay?
    @State private var metric: CalendarMetric = .steps

    private let calendar = Calendar.current
    private var today: DayKey { activity.today }
    private var monthDays: [DayKey?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let offset = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: offset) + range.map { day in
            DayKey(year: calendar.component(.year, from: month), month: calendar.component(.month, from: month), day: day)
        }.map(Optional.some)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                Picker("Metric", selection: $metric) {
                    ForEach(availableMetrics, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Card {
                    VStack(spacing: Space.s) {
                        HStack {
                            Button { moveMonth(-1) } label: { Image(systemName: "chevron.left") }
                                .accessibilityLabel("Previous month")
                            Spacer()
                            Text(month.formatted(.dateTime.month(.wide).year()))
                                .font(Typography.sectionTitle)
                            Spacer()
                            Button { moveMonth(1) } label: { Image(systemName: "chevron.right") }
                                .disabled(!canMoveForward)
                                .accessibilityLabel("Next month")
                        }
                        HStack(spacing: 0) {
                            ForEach(weekdaySymbols, id: \.self) { symbol in
                                Text(symbol)
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                            ForEach(Array(monthDays.enumerated()), id: \.offset) { _, day in
                                if let day {
                                    dayCell(day)
                                } else {
                                    Color.clear.frame(height: 48)
                                }
                            }
                        }
                    }
                }
                Card {
                    HStack(spacing: Space.s) {
                        Circle().fill(metric.tint(theme)).frame(width: 9, height: 9)
                        Text(metric.legend)
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                        Spacer()
                        Label("Note", systemImage: "text.bubble")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if let annotationDays = monthAnnotationDays, !annotationDays.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Text("Notes this month").font(Typography.sectionTitle)
                            ForEach(annotationDays, id: \.description) { day in
                                if let annotation = preferences.snapshot.calendarAnnotations[day.description] {
                                    Button { selected = CalendarDay(day) } label: {
                                        HStack {
                                            Label(annotation.kind.title, systemImage: annotationSymbol(annotation.kind))
                                            Spacer()
                                            Text(day.startDate().formatted(.dateTime.day().month(.abbreviated)))
                                        }
                                        .font(Typography.label)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.hydration, theme.recovery]) }
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
        .sheet(item: $selected) { item in
            CalendarAnnotationSheet(day: item.day)
                .presentationDetents([.medium, .large])
        }
    }

    private func dayCell(_ day: DayKey) -> some View {
        let isFuture = day > today
        let value = metric.value(on: day, activity: activity, hydration: hydration, scores: scores)
        let goal = metric.goal(on: day, preferences: preferences)
        let progress = value.map { GoalProgress(value: $0, goal: goal).fraction } ?? 0
        let hasNote = preferences.snapshot.calendarAnnotations[day.description] != nil
        return Button { selected = CalendarDay(day) } label: {
            VStack(spacing: 3) {
                Text("\(day.day)")
                    .font(.system(.caption, design: .rounded, weight: day == today ? .bold : .regular))
                    .foregroundStyle(isFuture ? theme.tertiaryText : theme.primaryText)
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.rule)
                    Capsule().fill(metric.tint(theme)).frame(width: 30 * progress)
                }
                .frame(width: 30, height: 3)
                if hasNote {
                    Image(systemName: "text.bubble.fill")
                        .font(.system(size: 7))
                        .foregroundStyle(theme.highlight)
                        .frame(height: 8)
                } else {
                    Color.clear.frame(height: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(day == today ? theme.card : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .accessibilityLabel(day.startDate().formatted(date: .complete, time: .omitted))
        .accessibilityValue(value.map { "\(Int($0)) of \(Int(goal)) \(metric.title.lowercased())" } ?? "No recorded data")
        .accessibilityHint(hasNote ? "Has a personal annotation" : "Double tap to add an annotation")
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let leading = Array(symbols.dropFirst(calendar.firstWeekday - 1))
        let trailing = Array(symbols.prefix(calendar.firstWeekday - 1))
        return leading + trailing
    }

    private var canMoveForward: Bool {
        guard let current = calendar.dateInterval(of: .month, for: today.startDate())?.start else { return false }
        return month < current
    }

    private var availableMetrics: [CalendarMetric] {
        services.purchases.isSupporter ? CalendarMetric.allCases : [.steps, .water]
    }

    private var monthAnnotationDays: [DayKey]? {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return nil }
        let year = calendar.component(.year, from: month)
        let monthValue = calendar.component(.month, from: month)
        return range.map { DayKey(year: year, month: monthValue, day: $0) }
            .filter { preferences.snapshot.calendarAnnotations[$0.description] != nil }
    }

    private func moveMonth(_ count: Int) {
        guard let next = calendar.date(byAdding: .month, value: count, to: month) else { return }
        month = next
        Haptics.tick()
    }

    private func annotationSymbol(_ kind: CalendarAnnotationKind) -> String {
        switch kind {
        case .travel: "airplane"
        case .illness: "cross.case"
        case .note: "text.bubble"
        }
    }
}

@MainActor
private enum CalendarMetric: String, CaseIterable {
    case steps, water, recovery, strain
    var title: String {
        switch self {
        case .steps: "Steps"
        case .water: "Water"
        case .recovery: "Recovery"
        case .strain: "Strain"
        }
    }
    var legend: String {
        switch self {
        case .steps: "Step goal progress"
        case .water: "Water goal progress"
        case .recovery: "Recovery score"
        case .strain: "Strain score"
        }
    }
    func tint(_ theme: Theme) -> Color {
        switch self {
        case .steps: theme.activity
        case .water: theme.hydration
        case .recovery: theme.recovery
        case .strain: theme.strain
        }
    }
    func value(on day: DayKey, activity: ActivityStore, hydration: HydrationStore, scores: ScoresStore) -> Double? {
        switch self {
        case .steps: day == activity.today ? activity.todaySteps : activity.dailySteps[day]
        case .water: hydration.total(on: day)
        case .recovery: scores.series(.recovery)[day]
        case .strain: scores.series(.strain)[day]
        }
    }
    func goal(on day: DayKey, preferences: Preferences) -> Double {
        switch self {
        case .steps: Double(preferences.stepGoal(on: day))
        case .water: preferences.waterGoal(on: day)
        case .recovery, .strain: 100
        }
    }
}

private struct CalendarDay: Identifiable {
    let day: DayKey
    var id: DayKey { day }
    init(_ day: DayKey) { self.day = day }
}

private struct CalendarAnnotationSheet: View {
    @Environment(Preferences.self) private var preferences
    @Environment(\.dismiss) private var dismiss
    let day: DayKey
    @State private var kind: CalendarAnnotationKind = .note
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $kind) {
                    ForEach(CalendarAnnotationKind.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                TextField("Optional details", text: $note, axis: .vertical)
                    .lineLimit(2...4)
                if preferences.snapshot.calendarAnnotations[day.description] != nil {
                    Button("Remove annotation", role: .destructive) {
                        preferences.update { $0.calendarAnnotations.removeValue(forKey: day.description) }
                        dismiss()
                    }
                }
            }
            .navigationTitle(day.startDate().formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        preferences.update { $0.calendarAnnotations[day.description] = CalendarAnnotation(kind: kind, note: note) }
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let saved = preferences.snapshot.calendarAnnotations[day.description] {
                    kind = saved.kind
                    note = saved.note
                }
            }
        }
    }
}
