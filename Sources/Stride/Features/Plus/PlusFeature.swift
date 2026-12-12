import Foundation

/// The 25 things Stride Plus unlocks (the Plus rows of
/// docs/product/feature-expansion.md). Everything else in the app is free,
/// and nothing someone already logged is ever locked away from them.
///
/// Screens check `PlusAccess.isUnlocked`. When it's false they show a
/// `PlusLockedCard` for one of these, and the paywall opens on it.
enum PlusFeature: String, CaseIterable, Identifiable, Sendable {
    // Coach and AI
    case weeklyRecap, monthlyNarrative, habitExperiment, coachLibrary, hydrationSuggestions
    // Insights
    case baselines, yearOverYear, correlations, sleepTrends, trainingCalendar, seasonalBaselines
    // Plans
    case planPresets, savedPlans, trainingBlocks, windDown, zoneWalks, routeHistory
    // Reports and sharing
    case pdfReports, csvExport, advancedReports, challenges
    // Look
    case dashboardOrder, savedLayouts, widgetMetrics, widgetPacks

    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable {
        case coach = "Coach and AI"
        case insights = "Deeper insights"
        case plans = "Plans and training"
        case reports = "Reports and sharing"
        case look = "Your layout"
        var id: String { rawValue }
    }

    var group: Group {
        switch self {
        case .weeklyRecap, .monthlyNarrative, .habitExperiment, .coachLibrary, .hydrationSuggestions: .coach
        case .baselines, .yearOverYear, .correlations, .sleepTrends, .trainingCalendar, .seasonalBaselines: .insights
        case .planPresets, .savedPlans, .trainingBlocks, .windDown, .zoneWalks, .routeHistory: .plans
        case .pdfReports, .csvExport, .advancedReports, .challenges: .reports
        case .dashboardOrder, .savedLayouts, .widgetMetrics, .widgetPacks: .look
        }
    }

    var title: String {
        switch self {
        case .weeklyRecap: "Weekly AI recap"
        case .monthlyNarrative: "Monthly AI story"
        case .habitExperiment: "Weekly habit experiments"
        case .coachLibrary: "Coach conversation library"
        case .hydrationSuggestions: "Adaptive water goal"
        case .baselines: "90-day baselines"
        case .yearOverYear: "Year over year"
        case .correlations: "What moves your numbers"
        case .sleepTrends: "13-month sleep trends"
        case .trainingCalendar: "Training-load calendar"
        case .seasonalBaselines: "Seasonal baselines"
        case .planPresets: "Travel and schedule presets"
        case .savedPlans: "Several saved plans"
        case .trainingBlocks: "Recovery-aware training blocks"
        case .windDown: "Bedtime wind-down planner"
        case .zoneWalks: "Heart-rate zone walks"
        case .routeHistory: "Route and pace history"
        case .pdfReports: "PDF reports"
        case .csvExport: "CSV export"
        case .advancedReports: "Weekly and annual reports"
        case .challenges: "Private challenges"
        case .dashboardOrder: "Arrange Today"
        case .savedLayouts: "Saved layouts"
        case .widgetMetrics: "Custom widget metrics"
        case .widgetPacks: "Widget colour packs"
        }
    }

    /// One plain line on what it does for the person.
    var blurb: String {
        switch self {
        case .weeklyRecap: "A short read of your week, written on your iPhone from your own numbers."
        case .monthlyNarrative: "What changed this month and why, with the numbers it used."
        case .habitExperiment: "One small change to try for a week, then a check on whether it helped."
        case .coachLibrary: "Keep past coach chats on this iPhone and pick up where you left off."
        case .hydrationSuggestions: "A water goal that follows your activity and the weather."
        case .baselines: "Your normal range for sleep, heart rate and recovery, so a bad day stands out."
        case .yearOverYear: "This month against the same month last year."
        case .correlations: "See how sleep, steps and recovery pull on each other."
        case .sleepTrends: "Sleep stages and duration across more than a year."
        case .trainingCalendar: "Strain and recovery on one calendar, so heavy weeks are easy to spot."
        case .seasonalBaselines: "Compare winter with winter and summer with summer."
        case .planPresets: "Walking plans that fit travel days and busy weeks."
        case .savedPlans: "Keep more than one walking plan and switch between them."
        case .trainingBlocks: "Multi-week blocks that ease off when recovery is low."
        case .windDown: "A bedtime target and a reminder to start winding down."
        case .zoneWalks: "Walk in a heart-rate zone on Apple Watch, with taps when you drift out."
        case .routeHistory: "Your walking routes and pace over time, kept on this iPhone."
        case .pdfReports: "A clean PDF of your activity to keep or share with someone you trust."
        case .csvExport: "Your records as a spreadsheet file."
        case .advancedReports: "Shareable weekly and yearly summaries with more detail."
        case .challenges: "Step challenges with friends. You choose exactly what they see."
        case .dashboardOrder: "Put the Today cards in the order you read them."
        case .savedLayouts: "Save a few Today layouts and swap between them."
        case .widgetMetrics: "Choose which numbers your widgets show."
        case .widgetPacks: "Ocean, Sunset and Forest looks for your widgets."
        }
    }

    var symbol: String {
        switch self {
        case .weeklyRecap: "text.quote"
        case .monthlyNarrative: "book.pages"
        case .habitExperiment: "flask"
        case .coachLibrary: "bubble.left.and.text.bubble.right"
        case .hydrationSuggestions: "drop.degreesign"
        case .baselines: "waveform.path.ecg"
        case .yearOverYear: "calendar.badge.clock"
        case .correlations: "point.3.connected.trianglepath.dotted"
        case .sleepTrends: "bed.double"
        case .trainingCalendar: "calendar"
        case .seasonalBaselines: "leaf"
        case .planPresets: "suitcase"
        case .savedPlans: "list.bullet.rectangle"
        case .trainingBlocks: "square.stack.3d.up"
        case .windDown: "moon.stars"
        case .zoneWalks: "heart.circle"
        case .routeHistory: "map"
        case .pdfReports: "doc.richtext"
        case .csvExport: "tablecells"
        case .advancedReports: "chart.bar.doc.horizontal"
        case .challenges: "person.2"
        case .dashboardOrder: "rectangle.3.group"
        case .savedLayouts: "square.on.square"
        case .widgetMetrics: "widget.small"
        case .widgetPacks: "paintpalette"
        }
    }

    /// The four the paywall leads with. The rest are listed under them.
    static let headline: [PlusFeature] = [.weeklyRecap, .correlations, .baselines, .pdfReports]
}
