import SwiftUI
import ProjectGoKit

/// Hydration. The bottle is the hero; logging is one tap on a serving.
struct WaterView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .largeTitle) private var percentSize: CGFloat = 88
    @State private var selectedServing: Double?
    @State private var showUndo = false
    @State private var undoTask: Task<Void, Never>?
    @State private var editing: HydrationEntry?
    @State private var showingCustom = false

    private var today: DayKey { DayKey(.now) }
    private var unit: VolumeUnit { preferences.snapshot.volumeUnit }
    private var servings: [Double] {
        var seen = Set<Double>()
        return (unit.defaultServingsInMillilitres + preferences.snapshot.customServingsMillilitres)
            .filter { seen.insert($0).inserted }
    }

    var body: some View {
        let progress = GoalProgress(value: hydration.total(on: today), goal: preferences.waterGoal())
        ScrollView {
            VStack(spacing: 0) {
                ZStack {
                    WaterRing(fraction: progress.fraction)
                    VStack(spacing: 2) {
                        Text(VolumeFormat.short(progress.value, unit))
                            .font(Typography.hero(percentSize * 0.55))
                            .foregroundStyle(theme.primaryText)
                            .contentTransition(.numericText(value: progress.value))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(progress.isComplete ? "Goal reached" : "\(progress.percent)% of \(VolumeFormat.short(progress.goal, unit))")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                    }
                    .padding(Space.xl)
                    .accessibilityElement(children: .combine)
                }
                .frame(width: 240, height: 240)
                .frame(maxWidth: .infinity)
                .padding(.top, Space.l)

                HStack(spacing: Space.l) {
                    stat(VolumeFormat.short(progress.value, unit), "Drunk")
                    stat(VolumeFormat.short(progress.goal, unit), "Daily goal")
                    stat(VolumeFormat.short(progress.remaining, unit), "To go")
                }
                .padding(.horizontal, Space.page)
                .padding(.vertical, Space.l)

                logger
            }
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.hydration, theme.sleep, theme.hydration]) }
        .navigationTitle("Water")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) { undoBar }
        .sheet(item: $editing) { entry in
            EditWaterSheet(entry: entry, unit: unit)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showingCustom) {
            CustomServingSheet(unit: unit)
                .presentationDetents([.medium])
        }
        .onChange(of: progress.isComplete) { wasComplete, isComplete in
            if isComplete && !wasComplete { Haptics.celebrate() }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Typography.metric).foregroundStyle(theme.canvasText)
            Text(label).font(Typography.caption).foregroundStyle(theme.canvasSecondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var logger: some View {
        let serving = selectedServing ?? servings[min(1, servings.count - 1)]
        return VStack(alignment: .leading, spacing: Space.l) {
            ScrollView(.horizontal) {
                HStack(spacing: Space.xs) {
                    ForEach(servings, id: \.self) { amount in
                        Button(VolumeFormat.short(amount, unit)) {
                            selectedServing = amount
                            Haptics.tick()
                        }
                        .buttonStyle(ChipButtonStyle(tint: theme.sheetHydration, isSelected: amount == serving, label: theme.sheetOnAccent))
                    }
                    Button { showingCustom = true } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .buttonStyle(ChipButtonStyle(tint: theme.sheetHydration, isSelected: false))
                    .accessibilityLabel("Custom amount")
                }
            }
            .scrollIndicators(.hidden)

            Button("Add \(VolumeFormat.short(serving, unit))") {
                hydration.log(millilitres: serving)
                Haptics.commit()
                offerUndo()
            }
            .buttonStyle(PrimaryButtonStyle(tint: theme.sheetHydration, label: theme.sheetOnAccent))

            if let error = hydration.lastError {
                Text(error).font(Typography.caption).foregroundStyle(theme.warning)
            }

            SectionHeader(title: "Today")
            let entries = hydration.entries(on: today)
            if entries.isEmpty {
                Text("Nothing logged yet. Your first glass shows up here.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        entryRow(entry)
                        if entry.id != entries.last?.id { Divider().overlay(theme.sheetRule) }
                    }
                }
            }
        }
        .padding(Space.page)
        .padding(.bottom, 96)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet)
                .fill(theme.sheet)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func entryRow(_ entry: HydrationEntry) -> some View {
        HStack {
            Text(VolumeFormat.short(entry.millilitres, unit))
                .font(.system(.body, weight: .semibold).monospacedDigit())
                .foregroundStyle(theme.primaryText)
            if entry.source == .health {
                Text("Health").font(Typography.micro).foregroundStyle(theme.secondaryText)
            }
            Spacer()
            Text(entry.date, format: .dateTime.hour().minute())
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
            Menu {
                Button("Edit", systemImage: "pencil") { editing = entry }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    hydration.delete(entry.id)
                    offerUndo()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 44, height: 44)
                    .foregroundStyle(theme.secondaryText)
            }
            .accessibilityLabel("Options for \(VolumeFormat.spoken(entry.millilitres, unit)) at \(entry.date.formatted(date: .omitted, time: .shortened))")
        }
        .frame(minHeight: 52)
    }

    @ViewBuilder private var undoBar: some View {
        if showUndo && hydration.canUndo {
            HStack {
                Text("Water log updated").font(Typography.label)
                Spacer()
                Button("Undo") {
                    hydration.undo()
                    Haptics.tick()
                    withAnimation(Motion.resolve(Motion.press, reduceMotion)) { showUndo = false }
                }
                .font(.system(.subheadline, weight: .bold))
            }
            .foregroundStyle(theme.primaryText)
            .padding(.horizontal, Space.m)
            .frame(minHeight: 52)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.s)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// Shows the undo bar for five seconds after a change.
    private func offerUndo() {
        undoTask?.cancel()
        withAnimation(Motion.resolve(Motion.settle, reduceMotion)) { showUndo = true }
        undoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.resolve(Motion.settle, reduceMotion)) { showUndo = false }
        }
    }
}

private struct EditWaterSheet: View {
    let entry: HydrationEntry
    let unit: VolumeUnit
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.dismiss) private var dismiss
    @State private var amount: Double = 0
    @State private var time: Date = .now

    var body: some View {
        NavigationStack {
            Form {
                Stepper(value: $amount, in: stepperRange, step: stepSize) {
                    Text(VolumeFormat.short(unit.toMillilitres(amount), unit))
                        .monospacedDigit()
                }
                DatePicker("Time", selection: $time, in: ...Date.now)
            }
            .navigationTitle("Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        hydration.edit(entry.id, millilitres: unit.toMillilitres(amount), date: time)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            amount = unit.fromMillilitres(entry.millilitres).rounded()
            time = entry.date
        }
    }

    private var stepSize: Double { unit == .millilitres ? 25 : 1 }
    private var stepperRange: ClosedRange<Double> {
        unit.fromMillilitres(HydrationLimits.minimumSingleEntryMillilitres).rounded(.up)...unit.fromMillilitres(HydrationLimits.maximumSingleEntryMillilitres).rounded(.down)
    }
}

private struct CustomServingSheet: View {
    let unit: VolumeUnit
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.dismiss) private var dismiss
    @State private var amount: Double = 300

    var body: some View {
        NavigationStack {
            Form {
                Stepper(value: $amount, in: unit == .millilitres ? 10...2_000 : 1...67, step: unit == .millilitres ? 25 : 1) {
                    Text(VolumeFormat.short(unit.toMillilitres(amount), unit)).monospacedDigit()
                }
                Button("Log once") {
                    hydration.log(millilitres: unit.toMillilitres(amount))
                    Haptics.commit()
                    dismiss()
                }
                Button("Save as a serving size") {
                    let ml = unit.toMillilitres(amount)
                    preferences.update { snapshot in
                        if !snapshot.customServingsMillilitres.contains(ml) {
                            snapshot.customServingsMillilitres.append(ml)
                        }
                    }
                    dismiss()
                }
            }
            .navigationTitle("Custom amount")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onAppear { amount = unit == .millilitres ? 300 : 10 }
    }
}


/// Water progress as a ring that can pass 100% and keep going round.
private struct WaterRing: View {
    let fraction: Double
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(theme.rule, lineWidth: 16)
            Circle()
                .trim(from: 0, to: min(fraction, 1))
                .stroke(theme.hydration, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if fraction > 1 {
                Circle()
                    .trim(from: 0, to: min(fraction - 1, 1))
                    .stroke(theme.hydration.opacity(0.55), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(8)
        .animation(reduceMotion ? nil : Motion.settle, value: fraction)
        .accessibilityHidden(true)
    }
}
