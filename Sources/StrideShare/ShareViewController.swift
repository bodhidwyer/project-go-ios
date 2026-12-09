import StrideShared
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The share extension's entry point. Other apps show "Stride" in their
/// share sheet; shared text, links and images land in Stride under
/// Tools > Shared with Stride (through the App Group).
///
/// Named for Objective-C so Info.plist can point at it without the Swift
/// module prefix: NSExtensionPrincipalClass = StrideShareViewController.
@objc(StrideShareViewController)
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let model = ShareModel(context: extensionContext)
        let host = UIHostingController(rootView: ShareSheetView(model: model))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await model.load() }
    }
}

@MainActor
@Observable
final class ShareModel {
    var preview = ""
    var isLoading = true
    private weak var context: NSExtensionContext?

    init(context: NSExtensionContext?) {
        self.context = context
    }

    /// Reads the first link, text or image from what was shared.
    func load() async {
        defer { isLoading = false }
        let providers = (context?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
               let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
                preview = url.absoluteString
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
               let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                preview = text
                return
            }
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                preview = "An image from \(provider.suggestedName ?? "another app")"
                return
            }
        }
        preview = "Nothing Stride can read was shared."
    }

    func save() {
        SharedInbox.append(SharedInboxItem(text: preview))
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        context?.completeRequest(returningItems: nil)
    }

    func cancel() {
        context?.cancelRequest(withError: CocoaError(.userCancelled))
    }
}

struct ShareSheetView: View {
    @Bindable var model: ShareModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(.black)
                            .frame(width: 40, height: 40)
                            .overlay(Text("P").font(.headline.bold()).foregroundStyle(.white))
                        Text("Save to Stride").font(.headline)
                    }
                }
                Section("Shared") {
                    if model.isLoading {
                        ProgressView()
                    } else {
                        TextField("Note", text: $model.preview, axis: .vertical)
                            .lineLimit(3...10)
                    }
                }
            }
            .navigationTitle("Stride")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { model.save() }
                        .disabled(model.isLoading || model.preview.isEmpty)
                }
            }
        }
    }
}
