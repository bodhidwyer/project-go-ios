import ProjectGoKit
import SwiftUI

/// Stride Plus: private step challenges with friends. A challenge travels
/// as an invite link; each person sends their own progress as a link when
/// they want to. There's no account and no server, and nobody sees a
/// number that wasn't sent to them.
struct ChallengesView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @State private var creating = false

    private var store: ChallengeStore { services.challenges }

    var body: some View {
        @Bindable var store = store
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s) {
                if !services.plus.isUnlocked {
                    PlusLockedCard(feature: .challenges)
                } else {
                    nameCard(name: $store.displayName).entrance(0)
                    if let notice = store.notice {
                        Label(notice, systemImage: "checkmark.circle.fill")
                            .font(Typography.label)
                            .foregroundStyle(theme.success)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    if store.challenges.isEmpty {
                        emptyState.entrance(1)
                    } else {
                        ForEach(Array(store.challenges.enumerated()), id: \.element.id) { index, challenge in
                            ChallengeCard(challenge: challenge)
                                .entrance(min(index + 1, 6))
                        }
                    }
                    pasteRow.entrance(2)
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
            .animation(.easeOut(duration: 0.25), value: store.notice)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.strain, theme.hydration]) }
        .navigationTitle("Challenges")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if services.plus.isUnlocked {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New challenge", systemImage: "plus") { creating = true }
                }
            }
        }
        .sheet(isPresented: $creating) {
            NewChallengeSheet(today: activity.today)
                .environment(\.theme, theme)
        }
    }

    private func nameCard(name: Binding<String>) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Your name on progress links")
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                TextField("First name or nickname", text: name)
                    .font(Typography.body)
                    .textContentType(.nickname)
                    .submitLabel(.done)
                Text("Only the name, your step total and days met go in a link, and only when you send one.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private var emptyState: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                FeatureGlyph(symbol: "person.2", tint: theme.activity, size: 48)
                Text("Walk it out with friends")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Text("Start a challenge, send the invite link, and swap progress links as the days go by. Friends need Stride too.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Start a challenge") { creating = true }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
            }
        }
    }

    /// Links pasted from Messages or Mail, for when tapping one doesn't
    /// open Stride.
    private var pasteRow: some View {
        let challenges = store
        return Card {
            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Got a link from a friend?")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    Text("Copy the whole message, then paste it here.")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer()
                PasteButton(payloadType: String.self) { strings in
                    let text = strings.joined(separator: " ")
                    Task { @MainActor in
                        if let link = ChallengeLink.parse(text: text, scheme: AppConfiguration.urlScheme) {
                            challenges.open(link)
                            Haptics.commit()
                        } else {
                            challenges.notice = "That doesn't look like a Stride challenge link."
                            Haptics.warning()
                        }
                    }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
                .tint(theme.activity)
            }
        }
    }
}

private struct ChallengeCard: View {
    let challenge: Challenge
    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @State private var confirmLeave = false

    private struct Row: Identifiable {
        let id: UUID
        let name: String
        let total: Int
        let daysMet: Int
        let isMe: Bool
    }

    /// Daily steps with today's live count in place.
    private var steps: [DayKey: Double] {
        var all = activity.dailySteps
        if let today = activity.todaySteps { all[activity.today] = today }
        return all
    }

    private var rows: [Row] {
        let mine = challenge.progress(steps: steps, today: activity.today)
        let me = Row(id: services.challenges.memberID, name: "You", total: mine.total, daysMet: mine.daysMet, isMe: true)
        let friends = challenge.members.map { Row(id: $0.id, name: $0.name, total: $0.total, daysMet: $0.daysMet, isMe: false) }
        return ([me] + friends).sorted { $0.total > $1.total }
    }

    private var status: String {
        let today = activity.today
        if today < challenge.startDay {
            return "Starts \(challenge.startDay.startDate().formatted(.dateTime.weekday(.wide).day().month()))"
        }
        if today > challenge.endDay { return "Finished" }
        let day = challenge.startDay.days(until: today) + 1
        return "Day \(day) of \(challenge.days)"
    }

    var body: some View {
        let ranked = rows
        let leader = max(ranked.first?.total ?? 0, 1)
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(challenge.name)
                            .font(Typography.sectionTitle)
                            .foregroundStyle(theme.primaryText)
                        Text("\(status) · \(challenge.dailyTarget.formatted()) steps a day")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    Spacer()
                    Menu {
                        Button("Leave challenge", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { confirmLeave = true }
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Challenge options")
                }
                ForEach(Array(ranked.enumerated()), id: \.element.id) { place, row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(place + 1)")
                                .font(.app(.caption, weight: .bold).monospacedDigit())
                                .foregroundStyle(theme.secondaryText)
                                .frame(width: 18, alignment: .leading)
                            Text(row.name)
                                .font(.app(.subheadline, weight: row.isMe ? .bold : .medium))
                                .foregroundStyle(theme.primaryText)
                            Spacer()
                            Text(row.total.formatted())
                                .font(.app(.subheadline, weight: .semibold).monospacedDigit())
                                .foregroundStyle(theme.primaryText)
                                .contentTransition(.numericText(value: Double(row.total)))
                        }
                        ProgressCapsule(fraction: Double(row.total) / Double(leader), tint: row.isMe ? theme.activity : theme.hydration)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue("\(row.daysMet) days met")
                }
                HStack(spacing: Space.xs) {
                    if let invite = ChallengeLink.inviteURL(for: challenge, scheme: AppConfiguration.urlScheme) {
                        ShareLink(item: invite, message: Text("Join my Stride step challenge, \(challenge.name): \(challenge.days) days, \(challenge.dailyTarget.formatted()) steps a day.")) {
                            Label("Invite", systemImage: "person.badge.plus")
                        }
                        .buttonStyle(ChipButtonStyle(tint: theme.activity, isSelected: false))
                    }
                    if let progress = services.challenges.progressLink(for: challenge, steps: steps, today: activity.today) {
                        ShareLink(item: progress, message: Text("My progress in \(challenge.name)")) {
                            Label("Send my progress", systemImage: "arrow.up.forward.circle")
                        }
                        .buttonStyle(ChipButtonStyle(tint: theme.activity))
                    }
                }
            }
        }
        .confirmationDialog("Leave \(challenge.name)?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { services.challenges.delete(challenge.id) }
        } message: {
            Text("Friends' progress for it is removed from this iPhone.")
        }
    }
}

private struct NewChallengeSheet: View {
    let today: DayKey
    @Environment(FeatureServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var name = ""
    @State private var days = 7
    @State private var target = 8_000
    @State private var startsTomorrow = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Office week, Family walk…", text: $name)
                }
                Section {
                    Stepper("\(days) days", value: $days, in: Challenge.dayRange)
                    Stepper("\(target.formatted()) steps a day", value: $target, in: Challenge.targetRange, step: 500)
                    Toggle("Start tomorrow", isOn: $startsTomorrow)
                } footer: {
                    Text("Everyone's total counts every step from the first day to the last. A day is met at \(target.formatted()) steps.")
                }
            }
            .navigationTitle("New challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let start = startsTomorrow ? today.adding(days: 1) : today
                        if services.challenges.create(name: name, startDay: start, days: days, dailyTarget: target) != nil {
                            Haptics.celebrate()
                            dismiss()
                        }
                    }
                    .disabled(ChallengeLink.clean(name, limit: Challenge.nameLimit).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
