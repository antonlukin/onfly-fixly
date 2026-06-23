import AppKit

/// Snapshot of the general pasteboard so we can restore the user's clipboard
/// after borrowing it for the copy/paste round-trip.
struct PasteboardSnapshot {
    /// All items captured as (type -> data) maps, preserving non-text content
    /// (images, files, RTF) where possible.
    let items: [[NSPasteboard.PasteboardType: Data]]
    let changeCount: Int
}

enum PasteboardBridge {
    private static var pb: NSPasteboard { .general }

    static var changeCount: Int { pb.changeCount }

    /// Capture every item and all its representations.
    static func snapshot() -> PasteboardSnapshot {
        var captured: [[NSPasteboard.PasteboardType: Data]] = []
        for item in pb.pasteboardItems ?? [] {
            var map: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    map[type] = data
                }
            }
            if !map.isEmpty { captured.append(map) }
        }
        return PasteboardSnapshot(items: captured, changeCount: pb.changeCount)
    }

    /// Restore a previously captured snapshot.
    static func restore(_ snapshot: PasteboardSnapshot) {
        pb.clearContents()
        guard !snapshot.items.isEmpty else { return }
        var newItems: [NSPasteboardItem] = []
        for map in snapshot.items {
            let item = NSPasteboardItem()
            for (type, data) in map {
                item.setData(data, forType: type)
            }
            newItems.append(item)
        }
        pb.writeObjects(newItems)
    }

    /// Read plain-text contents (string), if any.
    static func readString() -> String? {
        pb.string(forType: .string)
    }

    /// Write plain text, marking it transient so it does not propagate to
    /// Universal Clipboard / Handoff on other devices.
    static func writeTransientString(_ text: String) {
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Hint to clipboard managers / Handoff that this is a transient value.
        item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        pb.writeObjects([item])
    }

    /// Poll until `changeCount` advances past `previous`, or the deadline passes.
    /// Returns true if the pasteboard changed (i.e. the copy actually produced data).
    static func waitForChange(after previous: Int,
                              timeout: TimeInterval,
                              pollInterval: TimeInterval = 0.015) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if pb.changeCount != previous { return true }
            try? await Task.sleep(nanoseconds: UInt64(pollInterval * 1_000_000_000))
        }
        return pb.changeCount != previous
    }
}
