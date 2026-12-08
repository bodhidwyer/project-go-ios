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
            VStack(spacing: Space.m) {
                ZStack {
                    WaterGlobe(fraction: progress.ratio)
                    VStack(spacing: 2) {
                        Text(VolumeFormat.short(progress.value, unit))
                            .font(Typography.hero(percentSize * 0.5))
                            .foregroundStyle(theme.primaryText)
                            .contentTransition(.numericText(value: progress.value))
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(progress.isComplete ? "Goal reached" : "\(progress.percent)% of \(VolumeFormat.short(progress.goal, unit))")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(theme.primaryText.opacity(0.8))
                    }
                    .padding(Space.xl)
                    .accessibilityElement(children: .combine)
                }
                .frame(width: 250, height: 250)
                .frame(maxWidth: .infinity)
                .padding(.top, Space.m)

                Card {
                    HStack(spacing: Space.m) {
                        stat(VolumeFormat.short(progress.value, unit), "Drunk")
                        stat(VolumeFormat.short(progress.goal, unit), "Daily goal")
                        stat(VolumeFormat.short(progress.remaining, unit), "To go")
                    }
                }

                logger
                history
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, 96)
        }
        .scrollIndicators(.hidden)
        .fixtureScrollAnchor()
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
            Text(value)
                .font(Typography.metricSmall)
                .foregroundStyle(theme.primaryText)
                .minimumScaleFactor(0.8)
                .lineLimit(1)
            Text(label).font(Typography.caption).foregroundStyle(theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var logger: some View {
        let serving = selectedServing ?? servings[min(1, servings.count - 1)]
        return VStack(alignment: .leading, spacing: Space.s) {
            ScrollView(.horizontal) {
                GlassGroup(spacing: Space.xs) {
                    HStack(spacing: Space.xs) {
                        ForEach(servings, id: \.self) { amount in
                            let isSelected = amount == serving
                            Button {
                                selectedServing = amount
                                Haptics.tick()
                            } label: {
                                Text(VolumeFormat.short(amount, unit))
                                    .font(.system(.subheadline, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(isSelected ? theme.primaryText : theme.secondaryText)
                                    .padding(.horizontal, Space.m)
                                    .frame(minHeight: 44)
                                    .glassSurface(
                                        in: Capsule(),
                                        tint: isSelected ? theme.hydration.opacity(0.45) : nil,
                                        interactive: true,
                                        fallback: isSelected ? theme.hydration.opacity(0.25) : theme.card
                                    )
                            }
                            .buttonStyle(CardButtonStyle())
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                        Button { showingCustom = true } label: {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(theme.secondaryText)
                                .frame(width: 44, height: 44)
                                .glassSurface(in: Circle(), interactive: true, fallback: theme.card)
                        }
                        .buttonStyle(CardButtonStyle())
                        .accessibilityLabel("Custom amount")
                    }
                    .padding(.vertical, 2)
                }
            }
            .scrollIndicators(.hidden)

            Button {
                hydration.log(millilitres: serving)
                Haptics.commit()
                offerUndo()
            } label: {
                Label("Add \(VolumeFormat.short(serving, unit))", systemImage: "drop.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tint: theme.hydration, label: theme.onAccent))

            if let error = hydration.lastError {
                Text(error).font(Typography.caption).foregroundStyle(theme.warning)
            }
        }
    }

    private var history: some View {
        let entries = hydration.entries(on: today)
        return Card {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTitle(title: "Today", symbol: "list.bullet", tint: theme.hydration) {
                    if !entries.isEmpty {
                        Text(entries.count == 1 ? "1 drink" : "\(entries.count) drinks")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                if entries.isEmpty {
                    Text("Nothing logged yet. Your first glass shows up here.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                        .padding(.vertical, Space.xs)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            entryRow(entry)
                            if entry.id != entries.last?.id { Divider().overlay(theme.rule) }
                        }
                    }
                }
            }
        }
    }

    private func entryRow(_ entry: HydrationEntry) -> some View {
        HStack(spacing: Space.s) {
            Image(systemName: "drop.fill")
                .font(.system(.footnote, weight: .bold))
                .foregroundStyle(theme.hydration)
                .frame(width: 30, height: 30)
                .background(theme.hydration.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(VolumeFormat.short(entry.millilitres, unit))
                    .font(.system(.body, design: .rounded, weight: .semibold).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
                Text(entry.source == .health ? "From Apple Health" : "Logged here")
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
            }
            Spacer()
            Text(entry.date, format: .dateTime.hour().minute())
                .font(.system(.subheadline, design: .rounded).monospacedDigit())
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
        .frame(minHeight: 56)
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


/// Water progress as a glass bubble filling up, with a slowly moving
/// surface. Past 100% it stays full. With Reduce Motion on the surface is
/// still.
private struct WaterGlobe: View {
    let fraction: Double
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var level: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            ZStack {
                WaveFill(level: level, phase: phase * 0.45, amplitude: reduceMotion ? 0 : 6)
                    .fill(theme.hydration.opacity(0.28))
                WaveFill(level: level, phase: phase * 0.3 + 0.4, amplitude: reduceMotion ? 0 : 4)
                    .fill(LinearGradient(
                        colors: [theme.hydration.opacity(0.55), theme.hydration.opacity(0.4)],
                        startPoint: .top, endPoint: .bottom
                    ))
            }
            .clipShape(Circle())
        }
        .background(Circle().fill(theme.hydration.opacity(0.07)))
        .glassSurface(in: Circle(), tint: theme.hydration.opacity(0.08), fallback: .clear)
        .overlay(Circle().strokeBorder(theme.hydration.opacity(0.35), lineWidth: 1.5))
        .onAppear { settle() }
        .onChange(of: fraction) { _, _ in settle() }
        .accessibilityHidden(true)
    }

    private func settle() {
        let target = min(max(fraction, 0), 1)
        if reduceMotion {
            level = target
        } else {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.82)) { level = target }
        }
    }
}

/// The filled part of the globe: everything below a sine-wave surface.
private struct WaveFill: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let clamped = min(max(level, 0), 1)
        guard clamped > 0 else { return path }
        let surface = rect.maxY - rect.height * CGFloat(clamped)
        // Calm the wave near empty and full so it doesn't poke out.
        let calm = CGFloat(min(clamped, 1 - clamped) * 6).clamped(to: 0...1)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        let wavelength = rect.width * 0.9
        stride(from: rect.minX, through: rect.maxX, by: 2).forEach { x in
            let y = surface + sin((x / wavelength + CGFloat(phase)) * 2 * .pi) * amplitude * calm
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
