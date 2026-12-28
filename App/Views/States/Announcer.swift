import SwiftUI

/// What VoiceOver says on its own when a page without weather has something else to say, or the weather is there.
enum Spoken {
    /// The place first, then what a glance at the page gives.
    static func arrival(place: String, condition: String?, temperature: String?) -> String {
        [place, temperature, condition].compactMap(\.self).joined(separator: ", ")
    }

    /// - Parameter isUrgent: also while VoiceOver is about to say where it stands now.
    @MainActor static func announce(_ text: String, isUrgent: Bool = false) {
        var text = AttributedString(text)
        if isUrgent { text.accessibilitySpeechAnnouncementPriority = .high }
        AccessibilityNotification.Announcement(text).post()
    }
}
