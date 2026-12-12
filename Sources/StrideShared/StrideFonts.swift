import CoreText
import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

/// Registers the Geist font files for the current process.
///
/// The iPhone app lists them under `UIAppFonts`, so it doesn't need this.
/// Extensions and the Watch app do: a widget runs in its own process and
/// only sees fonts it registers itself. The files live once, in the app
/// bundle; an extension finds them in the app that contains it
/// (`Stride.app/PlugIns/X.appex` sits two folders below `Stride.app`).
///
/// This file is compiled into StrideShared and, file by file, into the
/// Xcode-only widget and Watch targets (see project.yml).
public enum StrideFonts {
    public static let files = ["Geist-Regular", "Geist-Medium", "Geist-SemiBold", "Geist-Bold"]

    /// Safe to call more than once: the work runs the first time only.
    public static func register() {
        _ = registered
    }

    private static let registered: Bool = {
        for name in files {
            guard let url = locate(name) else { continue }
            // Fails harmlessly if the font is already registered.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return true
    }()

    private static func locate(_ name: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: "ttf") { return url }
        let bundle = Bundle.main.bundleURL
        guard bundle.pathExtension == "appex" else { return nil }
        let host = bundle.deletingLastPathComponent().deletingLastPathComponent()
        let url = host.appendingPathComponent("\(name).ttf")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

#if canImport(SwiftUI)
public extension Font {
    /// Geist at a fixed size, for widgets and complications. Call
    /// `StrideFonts.register()` first; the system font stands in until then.
    static func geist(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String = switch weight {
        case .bold, .heavy, .black: "Geist-Bold"
        case .semibold: "Geist-SemiBold"
        case .medium: "Geist-Medium"
        default: "Geist-Regular"
        }
        return .custom(name, fixedSize: size)
    }
}
#endif
