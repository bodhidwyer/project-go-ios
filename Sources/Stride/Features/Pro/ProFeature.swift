import Foundation

/// The 25 things Stride Pro unlocks. Everything else in the app is free.
/// Screens ask `ProAccess.isPro` and, when it's false, show a
/// `ProLockedCard` naming one of these.
enum ProFeature: String, CaseIterable, Identifiable, Sendable {
    // Coach and AI
    case weeklyReview, monthlyReport, askYourData, walkPlanner, sleepExplainer
    case readiness, journalReflections, goalTuner, coachMemory, smartReminders
    // Insights
    case longTrends, correlations, sleepDebt, recoveryOutlook, caffeineCutoff
    // Habits and tools
    case unlimitedHabits, breathingPatterns, weekdayGoals, streakFreeze, csvExport, pdfReport
    // Look and glanceables
    case premiumThemes, dashboardWidget, lockScreenScores, watchScores

    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable {
        case coach = "Coach and AI"
        case insights = "Deeper insights"
        case tools = "Habits and tools"
        case look = "Look and glanceables"
        var id: String { rawValue }
    }

    var group: Group {
        switch self {
        case .weeklyReview, .monthlyReport, .askYourData, .walkPlanner, .sleepExplainer,
             .readiness, .journalReflections, .goalTuner, .coachMemory, .smartReminders:
            .coach
        case .longTrends, .correlations, .sleepDebt, .recoveryOutlook, .caffeineCutoff:
            .insights
        case .unlimitedHabits, .breathingPatterns, .weekdayGoals, .streakFreeze, .csvExport, .pdfReport:
            .tools
        case .premiumThemes, .dashboardWidget, .lockScreenScores, .watchScores:
            .look
        }
    }

    var title: String {
        switch self {
        case .weeklyReview: "Weekly review"
        case .monthlyReport: "Monthly report"
        case .askYourData: "Ask your data"
        case .walkPlanner: "Walk planner"
        case .sleepExplainer: "Sleep explained"
        case .readiness: "Training readiness"
        case .journalReflections: "Journal reflections"
        case .goalTuner: "Goal tuner"
        case .coachMemory: "Coach memory"
        case .smartReminders: "Smart reminder timing"
        case .longTrends: "90-day and 1-year trends"
        case .correlations: "What moves your numbers"
        case .sleepDebt: "Sleep debt"
        case .recoveryOutlook: "Recovery outlook"
        case .caffeineCutoff: "Caffeine cutoff"
        case .unlimitedHabits: "Unlimited habits"
        case .breathingPatterns: "More breathing patterns"
        case .weekdayGoals: "Weekday step goals"
        case .streakFreeze: "Streak freeze"
        case .csvExport: "CSV export"
        case .pdfReport: "PDF health report"
        case .premiumThemes: "Premium themes"
        case .dashboardWidget: "Large dashboard widget"
        case .lockScreenScores: "Lock Screen scores"
        case .watchScores: "Watch score complications"
        }
    }

    var blurb: String {
        switch self {
        case .weeklyReview: "A short written look back at your week, every Monday."
        case .monthlyReport: "What changed this month, and one thing to try next."
        case .askYourData: "Ask about your own history in plain words."
        case .walkPlanner: "A walk shaped to today's recovery, weather and free time."
        case .sleepExplainer: "Why last night scored the way it did."
        case .readiness: "Push, hold or rest, worked out from recovery and strain."
        case .journalReflections: "Patterns in your mood and journal, written back to you."
        case .goalTuner: "A step and water goal that fits how you actually move."
        case .coachMemory: "The coach remembers what you told it last time."
        case .smartReminders: "Reminders that land when you usually have time."
        case .longTrends: "See three months or a whole year at once."
        case .correlations: "Which habits line up with your best sleep and recovery."
        case .sleepDebt: "How much sleep you owe over the last two weeks."
        case .recoveryOutlook: "An estimate of tomorrow's recovery from today's choices."
        case .caffeineCutoff: "When your last coffee should be, given your bedtime."
        case .unlimitedHabits: "Track as many habits as you like. Free has three."
        case .breathingPatterns: "4-7-8, coherent and physiological sigh patterns."
        case .weekdayGoals: "A different step goal for each day of the week."
        case .streakFreeze: "One rest day a week that doesn't break your streak."
        case .csvExport: "Every day's numbers as a spreadsheet."
        case .pdfReport: "A clean 30-day report to save or share."
        case .premiumThemes: "Glacier, Ember, Forest and Mono."
        case .dashboardWidget: "Steps, water and all three scores on one large widget."
        case .lockScreenScores: "Sleep, recovery and strain on your Lock Screen."
        case .watchScores: "Your three scores on any Watch face."
        }
    }

    var symbol: String {
        switch self {
        case .weeklyReview: "calendar.badge.checkmark"
        case .monthlyReport: "doc.text.magnifyingglass"
        case .askYourData: "text.bubble"
        case .walkPlanner: "map"
        case .sleepExplainer: "moon.stars"
        case .readiness: "gauge.with.dots.needle.67percent"
        case .journalReflections: "book.pages"
        case .goalTuner: "dial.medium"
        case .coachMemory: "brain"
        case .smartReminders: "bell.badge"
        case .longTrends: "chart.xyaxis.line"
        case .correlations: "point.3.connected.trianglepath.dotted"
        case .sleepDebt: "bed.double"
        case .recoveryOutlook: "chart.line.uptrend.xyaxis"
        case .caffeineCutoff: "cup.and.saucer"
        case .unlimitedHabits: "checklist"
        case .breathingPatterns: "wind"
        case .weekdayGoals: "calendar"
        case .streakFreeze: "snowflake"
        case .csvExport: "tablecells"
        case .pdfReport: "doc.richtext"
        case .premiumThemes: "paintpalette"
        case .dashboardWidget: "rectangle.3.group"
        case .lockScreenScores: "lock.iphone"
        case .watchScores: "applewatch"
        }
    }

    /// The headline benefits on the Pro plan card. The paywall lists the
    /// rest underneath, grouped.
    static let headline: [ProFeature] = [.weeklyReview, .askYourData, .longTrends, .correlations]
}
