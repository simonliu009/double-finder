import Foundation
import QuickLookUI

/// An item for Apple's floating Quick Look panel. Remote files start without a
/// URL while they are materialized, then refresh the same preview item in place.
final class SystemQuickLookItem: NSObject, QLPreviewItem {
    @objc dynamic var previewItemURL: URL?
    @objc dynamic var previewItemTitle: String?

    init(url: URL?, title: String) {
        previewItemURL = url
        previewItemTitle = title
        super.init()
    }
}
