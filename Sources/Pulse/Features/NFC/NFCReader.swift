@preconcurrency import CoreNFC
import Foundation
import Observation

struct NFCRecordPayload: Identifiable, Sendable {
    let id = UUID()
    let type: String
    let value: String
}

/// Reads NDEF tags and decodes their records.
///
/// REQUIRES A PAID TEAM: needs the NFC Tag Reading capability on the App ID
/// and the com.apple.developer.nfc.readersession.formats entitlement. Needs
/// an iPhone 7 or later; not available in the Simulator.
@MainActor
protocol NFCReading: AnyObject {
    var isAvailable: Bool { get }
    var records: [NFCRecordPayload] { get }
    var message: String? { get }
    func scan()
}

@MainActor
@Observable
final class NFCReader: NSObject, NFCReading {
    private(set) var records: [NFCRecordPayload] = []
    private(set) var message: String?
    @ObservationIgnored private var session: NFCNDEFReaderSession?

    var isAvailable: Bool { NFCNDEFReaderSession.readingAvailable }

    func scan() {
        guard isAvailable else {
            message = "This iPhone can't read NFC tags."
            return
        }
        records = []
        message = nil
        // Delegate callbacks on the main queue.
        session = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: true)
        session?.alertMessage = "Hold the top of your iPhone near the tag."
        session?.begin()
    }

    nonisolated static func decode(_ record: NFCNDEFPayload) -> NFCRecordPayload {
        if let url = record.wellKnownTypeURIPayload() {
            return NFCRecordPayload(type: "Link", value: url.absoluteString)
        }
        let (text, _) = record.wellKnownTypeTextPayload()
        if let text {
            return NFCRecordPayload(type: "Text", value: text)
        }
        let type = String(data: record.type, encoding: .utf8) ?? "Unknown"
        let value = String(data: record.payload, encoding: .utf8)
            ?? record.payload.map { String(format: "%02x", $0) }.joined(separator: " ")
        return NFCRecordPayload(type: type.isEmpty ? "Data" : type, value: value)
    }
}

extension NFCReader: NFCNDEFReaderSessionDelegate {
    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        let decoded = messages.flatMap { $0.records.map(Self.decode) }
        MainActor.assumeIsolated {
            records = decoded
            message = decoded.isEmpty ? "The tag is empty." : nil
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        let code = (error as? NFCReaderError)?.code
        let text = error.localizedDescription
        MainActor.assumeIsolated {
            // Finishing after a read, or the person tapping Cancel, isn't an error.
            if code != .readerSessionInvalidationErrorFirstNDEFTagRead,
               code != .readerSessionInvalidationErrorUserCanceled {
                message = text
            }
            self.session = nil
        }
    }

    nonisolated func readerSessionDidBecomeActive(_ session: NFCNDEFReaderSession) {}
}
