import SwiftUI

private struct IsCurrentPageKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// False for the pages next to the one showing in the month's pager. A
    /// pager keeps neighbors alive, so each page adds its title and buttons
    /// to the navigation bar only while it's the current one.
    var isCurrentPage: Bool {
        get { self[IsCurrentPageKey.self] }
        set { self[IsCurrentPageKey.self] = newValue }
    }
}
