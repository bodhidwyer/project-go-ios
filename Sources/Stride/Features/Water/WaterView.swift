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
    /// Goes up by one for each drink added with the big button; the globe
    /// drops one in for each.
    @State private var pours = 0
    /// Goes up by one when the day's goal is reached, for the globe's pulse.
    @State private var celebrations = 0
    @Namespace private var servingPill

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
                    WaterGlobe(fraction: progress.ratio, pours: pours, celebrations: celebrations)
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
                .entrance(0)

                Card {
                    HStack(spacing: Space.m) {
                        stat(VolumeFormat.short(progress.value, unit), "Drunk")
                        stat(VolumeFormat.short(progress.goal, unit), "Daily goal")
                        stat(VolumeFormat.short(progress.remaining, unit), "To go")
                    }
                }
                .entrance(1)

                logger
                    .entrance(2)
                history
                    .entrance(3)
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, 96)
        }
        .scrollIndicators(.hidden)
        .fixtureScrollAnchor()
        .background { AmbientBackdrop(tints: [theme.hydration, theme.sleep, theme.hydration]) }
        .navigationTitle("Water")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    WaterTimingView()
                } label: {
                    Image(systemName: "clock")
                }
                .accessibilityLabel("Hydration timing")
            }
        }
        .overlay(alignment: .bottom) { undoBar }
        .task { await playDemo() }
        .sheet(item: $editing) { entry in
            EditWaterSheet(entry: entry, unit: unit)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showingCustom) {
            CustomServingSheet(unit: unit)
                .presentationDetents([.medium])
        }
        .onChange(of: progress.isComplete) { wasComplete, isComplete in
            guard isComplete && !wasComplete else { return }
            // Wait for the drop to land, so the pulse and the tap of the
            // success haptic come with the water reaching the line.
            Task {
                try? await Task.sleep(for: .seconds(reduceMotion ? 0 : WaterGlobe.fall))
                celebrations += 1
                Haptics.celebrate()
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Typography.metricSmall)
                .foregroundStyle(theme.primaryText)
                .contentTransition(.numericText())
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
                                guard !isSelected else { return }
                                Haptics.tick()
                                withAnimation(Motion.resolve(Motion.glide, reduceMotion)) { selectedServing = amount }
                            } label: {
                                // The tinted fill belongs to the selection, not
                                // the chip, so it glides from one to the next.
                                Text(VolumeFormat.short(amount, unit))
                                    .font(.system(.subheadline, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(isSelected ? theme.primaryText : theme.secondaryText)
                                    .padding(.horizontal, Space.m)
                                    .frame(minHeight: 44)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(theme.hydration.opacity(0.38))
                                                .matchedGeometryEffect(id: "serving", in: servingPill)
                                        }
                                    }
                                    .glassSurface(in: Capsule(), interactive: true, fallback: theme.card)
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
                add(serving)
            } label: {
                Label("Add \(VolumeFormat.short(serving, unit))", systemImage: "drop.fill")
                    .symbolEffect(.bounce.down, value: pours)
                    .contentTransition(.numericText())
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
                            VStack(spacing: 0) {
                                entryRow(entry)
                                if entry.id != entries.last?.id { Divider().overlay(theme.rule) }
                            }
                            .transition(.rise)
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
                    withAnimation(Motion.resolve(Motion.settle, reduceMotion)) { hydration.delete(entry.id) }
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
                    withAnimation(Motion.resolve(Motion.settle, reduceMotion)) { hydration.undo() }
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

    /// Logs a drink from the big button: the globe drops it in.
    private func add(_ amount: Double) {
        pours += 1
        withAnimation(Motion.resolve(Motion.settle, reduceMotion)) {
            hydration.log(millilitres: amount)
        }
        Haptics.commit()
        offerUndo()
    }

    /// Motion recordings only (`-PGDemo water` in a Debug build).
    private func playDemo() async {
        #if DEBUG
        guard DemoScript.name == "water" else { return }
        guard await DemoScript.wait(2.4) else { return }
        add(servings[min(1, servings.count - 1)])
        guard await DemoScript.wait(1.8) else { return }
        let large = servings.max() ?? 500
        withAnimation(Motion.resolve(Motion.glide, reduceMotion)) { selectedServing = large }
        for _ in 0..<4 {
            guard await DemoScript.wait(1.7) else { return }
            add(large)
        }
        #endif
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
/// surface. Adding a drink with the big button drops one in: it falls to
/// the surface, splashes, and the water rises with a little overshoot while
/// the surface sloshes and settles. Past 100% it stays full. With Reduce
/// Motion on the surface is still, nothing falls, and the level just moves.
private struct WaterGlobe: View {
    let fraction: Double
    /// Goes up by one for each drink added with the button.
    let pours: Int
    /// Goes up by one when the goal is reached.
    let celebrations: Int
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Seconds a drop takes to fall to the surface.
    static let fall: Double = 0.45

    /// The level moves on a clock rather than a SwiftUI animation, so the
    /// splash, the ripple and the rise can all be timed from one moment.
    @State private var rise = Rise(from: 0, to: 0, start: .distantPast)
    @State private var drops: [Date] = []
    /// Draw at the full frame rate for a few seconds after a change, and at
    /// a gentle 30 a second the rest of the time.
    @State private var lively = false
    @State private var calmDown: Task<Void, Never>?

    var body: some View {
        let target = min(max(fraction, 0), 1)
        TimelineView(.animation(minimumInterval: lively ? nil : 1 / 30, paused: reduceMotion)) { context in
            let now = context.date
            let level = reduceMotion ? target : rise.level(at: now)
            let phase = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
            let slosh = reduceMotion ? Slosh.still : Slosh.after(now.timeIntervalSince(lastSplash))
            GeometryReader { proxy in
                let size = proxy.size
                ZStack {
                    WaveFill(level: level, phase: phase * 0.45, amplitude: reduceMotion ? 0 : 6 + 9 * slosh.energy, tilt: slosh.tilt)
                        .fill(theme.hydration.opacity(0.28))
                    WaveFill(level: level, phase: phase * 0.3 + 0.4, amplitude: reduceMotion ? 0 : 4 + 6 * slosh.energy, tilt: -slosh.tilt * 0.7)
                        .fill(LinearGradient(
                            colors: [theme.hydration.opacity(0.55), theme.hydration.opacity(0.4)],
                            startPoint: .top, endPoint: .bottom
                        ))
                    if !reduceMotion {
                        ForEach(drops, id: \.self) { start in
                            fallingDrop(released: start, now: now, size: size)
                            ripple(released: start, now: now, size: size)
                        }
                    }
                }
            }
            .clipShape(Circle())
        }
        .background(Circle().fill(theme.hydration.opacity(0.07)))
        .glassSurface(in: Circle(), tint: theme.hydration.opacity(0.08), fallback: .clear)
        .overlay(Circle().strokeBorder(theme.hydration.opacity(0.35), lineWidth: 1.5))
        .overlay { CompletionPulse(count: celebrations, tint: theme.hydration, shape: Circle()) }
        .onAppear { move(to: target, pour: false) }
        .onChange(of: Change(fraction: target, pours: pours)) { old, new in
            move(to: new.fraction, pour: new.pours > old.pours)
        }
        .accessibilityHidden(true)
    }

    /// Both inputs in one value, so a pour and the level it causes arrive
    /// as a single change.
    private struct Change: Equatable {
        let fraction: Double
        let pours: Int
    }

    private var lastSplash: Date {
        (drops.last ?? .distantPast).addingTimeInterval(Self.fall)
    }

    private func move(to target: Double, pour: Bool) {
        let now = Date.now
        let current = rise.level(at: now)
        var start = now
        if pour && !reduceMotion {
            // A drop into a full globe would land out of sight, so it just
            // splashes at the top.
            let released = current < 0.97 ? now : now.addingTimeInterval(-Self.fall)
            drops = drops.filter { now.timeIntervalSince($0) < 3 } + [released]
            start = released.addingTimeInterval(Self.fall)
        }
        rise = Rise(from: current, to: target, start: start)
        stayLively()
    }

    private func stayLively() {
        guard !reduceMotion else { return }
        lively = true
        calmDown?.cancel()
        calmDown = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            lively = false
        }
    }

    /// The drop in the air: it accelerates down and stretches as it goes.
    @ViewBuilder
    private func fallingDrop(released: Date, now: Date, size: CGSize) -> some View {
        let t = now.timeIntervalSince(released) / Self.fall
        if t >= 0, t < 1 {
            let top = size.height * 0.12
            let surface = size.height * (1 - CGFloat(rise.level(at: released.addingTimeInterval(Self.fall))))
            let y = top + (surface - top) * CGFloat(t * t)
            Image(systemName: "drop.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(theme.hydration)
                .scaleEffect(x: 1 - 0.12 * CGFloat(t), y: 1 + 0.3 * CGFloat(t), anchor: .bottom)
                .position(x: size.width / 2, y: y - 11)
        }
    }

    /// A ring spreading out over the surface where the drop went in.
    @ViewBuilder
    private func ripple(released: Date, now: Date, size: CGSize) -> some View {
        let landed = released.addingTimeInterval(Self.fall)
        let q = now.timeIntervalSince(landed) / 0.8
        if q >= 0, q < 1 {
            let y = size.height * (1 - CGFloat(rise.level(at: now)))
            Ellipse()
                .stroke(theme.hydration.opacity(0.8 * (1 - q)), lineWidth: 2)
                .frame(width: 26 + 110 * CGFloat(q), height: 6 + 16 * CGFloat(q))
                .position(x: size.width / 2, y: y)
        }
    }
}

/// The water level moving from one height to another on a spring that
/// overshoots a little, like water finding its level.
private struct Rise {
    var from: Double
    var to: Double
    var start: Date

    func level(at date: Date) -> Double {
        from + (to - from) * Self.spring(date.timeIntervalSince(start))
    }

    /// Step response of a lightly damped spring: 0 at the start, about 4%
    /// past 1 at the peak, settled after about a second.
    static func spring(_ t: Double) -> Double {
        guard t > 0 else { return 0 }
        guard t < 2 else { return 1 }
        let omega = 7.5
        let zeta = 0.72
        let damped = omega * (1 - zeta * zeta).squareRoot()
        let envelope = exp(-zeta * omega * t)
        return 1 - envelope * (cos(damped * t) + zeta * omega / damped * sin(damped * t))
    }
}

/// How hard the surface is moving after a drop lands.
private struct Slosh {
    /// 1 at the splash, fading to 0. Raises the waves.
    var energy: Double
    /// How far the surface rocks, in points at the rim.
    var tilt: CGFloat

    static let still = Slosh(energy: 0, tilt: 0)

    /// `t` is seconds since the splash.
    static func after(_ t: TimeInterval) -> Slosh {
        guard t >= 0, t < 3 else { return .still }
        return Slosh(
            energy: exp(-t * 2.2),
            tilt: CGFloat(sin(t * 2 * .pi * 1.1) * exp(-t * 2.4) * 12)
        )
    }
}

/// The filled part of the globe: everything below a sine-wave surface,
/// which can also rock from side to side (`tilt`, in points at the rim).
private struct WaveFill: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat
    var tilt: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        // Up to 4% over, from the spring's overshoot. The clip hides it.
        let clamped = min(max(level, 0), 1.04)
        guard clamped > 0 else { return path }
        let surface = rect.maxY - rect.height * CGFloat(clamped)
        // Calm the wave near empty and full so it doesn't poke out.
        let calm = CGFloat(min(clamped, max(1 - clamped, 0)) * 6).clamped(to: 0...1)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        let wavelength = rect.width * 0.9
        let half = rect.width / 2
        stride(from: rect.minX, through: rect.maxX, by: 2).forEach { x in
            let wave = sin((x / wavelength + CGFloat(phase)) * 2 * .pi) * amplitude
            let rock = tilt * (x - rect.midX) / half
            path.addLine(to: CGPoint(x: x, y: surface + (wave + rock) * calm))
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
