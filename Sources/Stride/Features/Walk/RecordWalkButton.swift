import SwiftUI

/// "Record a walk" under the walk card on Today. Shows the running walk's
/// distance instead while one is recording, and opens it again.
struct RecordWalkButton: View {
    @Environment(WalkRecorder.self) private var recorder
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme

    var body: some View {
        Button {
            Haptics.tick()
            router.showWalkRecorder = true
        } label: {
            Label(
                recorder.isRecording ? "Walk recording · \(recorder.distanceText)" : "Record a walk",
                systemImage: recorder.isRecording ? "record.circle" : "location.north.circle.fill"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChipButtonStyle(tint: theme.activity, isSelected: recorder.isRecording))
        .accessibilityHint("Follows your route with GPS and saves the walk to Apple Health")
    }
}

/// The same entry point in Tools.
struct RecordWalkRow: View {
    @Environment(TabRouter.self) private var router

    var body: some View {
        Button {
            router.showWalkRecorder = true
        } label: {
            Label {
                Text("Record a walk")
                    .foregroundStyle(.primary)
            } icon: {
                // Same look as the other rows in Tools.
                Image(systemName: "figure.walk.motion")
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.green, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
    }
}
