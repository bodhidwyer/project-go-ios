import SwiftUI
import ProjectGoKit

/// The day in order: waking up, workouts found in heart rate, drinks, goals
/// reached and falling asleep. Built from data the app already has, so it
/// needs nothing new from Health.
struct DayTimelineCard: View {
    let day: DayKey
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    struct Event: Identifiable {
        let id: String
        let date: Date
        let symbol: String
        let tint: Color
        let title: String
        let detail: String?
    }

    var body: some View {
        let events = self.events
        Card {
            if events.isEmpty {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Nothing here yet")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    Text("Waking up, workouts, drinks and goals show up here as they happen.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                        TimelineRow(event: event, isLast: index == events.count - 1)
                    }
                }
            }
        }
    }

    private var events: [Event] {
        let calendar = Calendar.current
        let interval = day.interval(in: calendar)
        let isToday = day == activity.today
        let unit = preferences.snapshot.volumeUnit
        let entry = scores.days[day]
        var result: [Event] = []

        if let night = entry?.night, let wake = night.wakeTime {
            let score = entry?.sleep.map { ", sleep score \($0.value)%" } ?? ""
            result.append(Event(
                id: "wake", date: wake, symbol: "sunrise.fill", tint: theme.sleep,
                title: "Woke up", detail: "\(ScoreCopy.duration(night.asleep)) asleep\(score)"
            ))
        }
        // Bedtime can fall either side of midnight, so check the night that
        // ended this morning and the one that ends tomorrow.
        let nights = [entry?.night, scores.days[day.adding(days: 1, calendar: calendar)]?.night].compactMap { $0 }
        for night in nights {
            if let bed = night.bedtime, interval.contains(bed) {
                result.append(Event(
                    id: "bed-\(bed.timeIntervalSince1970)", date: bed, symbol: "moon.zzz.fill", tint: theme.sleep,
                    title: "Fell asleep", detail: nil
                ))
            }
        }

        let resting = scores.restingHeartRate(on: day)
        for session in entry?.sessions ?? [] {
            let intensity = session.intensity(restingHeartRate: resting, maxHeartRate: scores.maxHeartRate)
            result.append(Event(
                id: "session-\(session.start.timeIntervalSince1970)", date: session.start,
                symbol: intensity.symbol, tint: theme.strain, title: intensity.title,
                detail: "\(ScoreCopy.duration(session.duration)), average \(Int(session.averageBPM.rounded())) bpm, peak \(Int(session.peakBPM.rounded()))"
            ))
        }

        let goal = preferences.waterGoal(on: day)
        var running = 0.0
        var goalShown = false
        for drink in hydration.entries(on: day).sorted(by: { $0.date < $1.date }) {
            running += drink.millilitres
            result.append(Event(
                id: "water-\(drink.id)", date: drink.date, symbol: "drop.fill", tint: theme.hydration,
                title: "Water", detail: VolumeFormat.short(drink.millilitres, unit)
            ))
            if !goalShown, running >= goal {
                goalShown = true
                result.append(Event(
                    id: "water-goal", date: drink.date.addingTimeInterval(1), symbol: "checkmark.circle.fill", tint: theme.hydration,
                    title: "Water goal reached", detail: VolumeFormat.short(goal, unit)
                ))
            }
        }

        let stepGoal = Double(preferences.stepGoal(on: day))
        if let hourly = activity.detail(on: day)?.hourlySteps,
           let reached = DayProgress.goalReached(hourly: hourly, goal: stepGoal, day: day, calendar: calendar) {
            result.append(Event(
                id: "step-goal", date: isToday ? min(reached, .now) : reached, symbol: "flag.checkered", tint: theme.activity,
                title: "Step goal reached", detail: "\(Int(stepGoal).formatted()) steps"
            ))
        }
        return result.sorted { $0.date < $1.date }
    }
}

private struct TimelineRow: View {
    let event: DayTimelineCard.Event
    let isLast: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Text(event.date, format: .dateTime.hour().minute())
                .font(.system(.caption, design: .rounded, weight: .medium).monospacedDigit())
                .foregroundStyle(theme.secondaryText)
                .frame(minWidth: 52, alignment: .trailing)
                .padding(.top, 6)
            Image(systemName: event.symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(event.tint)
                .frame(width: 28, height: 28)
                .background(event.tint.opacity(0.16), in: Circle())
                .frame(maxHeight: .infinity, alignment: .top)
                .background(alignment: .top) {
                    if !isLast {
                        Capsule()
                            .fill(theme.rule)
                            .frame(width: 2)
                            .padding(.top, 32)
                            .padding(.bottom, 4)
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                if let detail = event.detail {
                    Text(detail)
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 5)
            .padding(.bottom, isLast ? 0 : Space.m)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

extension ActivitySession.Intensity {
    var title: String {
        switch self {
        case .light: "Light activity"
        case .moderate: "Moderate activity"
        case .hard: "Vigorous activity"
        }
    }

    var symbol: String {
        switch self {
        case .light: "figure.walk"
        case .moderate: "figure.walk.motion"
        case .hard: "figure.run"
        }
    }
}
