import Foundation
import SwiftData

/// What the month's settings sheet edits: the month's color and which pages
/// it shows. A draft, so ✕ leaves the notebook untouched.
public struct MonthSettingsDraft: Equatable, Sendable {
    /// Nil means the default color for the month.
    public var colorHex: String?
    /// Pages shown, not counting Week pages (a month can hold several, so
    /// those stay under "Add page").
    public var pages: Set<PageKind>
    /// IDs of the month's pages in the order the person wants, Week pages
    /// included. Pages left out (just switched on) go after these. Empty
    /// means "leave the order alone".
    public var order: [UUID]

    public init(colorHex: String?, pages: Set<PageKind>, order: [UUID] = []) {
        self.colorHex = colorHex
        self.pages = pages
        self.order = order
    }
}

public extension Notebook {
    /// Pages the settings sheet can switch on or off.
    static let switchablePages: [PageKind] = PageKind.allCases.filter { $0 != .week }

    func monthSettingsDraft(for month: MonthKey) -> MonthSettingsDraft {
        MonthSettingsDraft(
            colorHex: pickedColorHex(for: month),
            pages: Set(pages(for: month).compactMap(\.kind).filter { $0 != .week }),
            order: pages(for: month).map(\.id)
        )
    }

    /// Writes `draft` to the notebook. A page switched off is soft-deleted;
    /// what was logged on it (moods, thoughts, bills) is kept by month and
    /// shows again if the page is switched back on.
    @MainActor
    func applyMonthSettings(_ draft: MonthSettingsDraft, for month: MonthKey, in context: ModelContext) {
        setColorHex(draft.colorHex, for: month)

        let live = pages(for: month)
        var nextOrder = (live.map(\.order).max() ?? -1) + 1
        for kind in Self.switchablePages {
            let existing = live.filter { $0.kind == kind }
            if draft.pages.contains(kind) {
                guard existing.isEmpty else { continue }
                context.insert(Page(kind: kind, month: month, order: nextOrder, notebook: self))
                nextOrder += 1
            } else {
                for page in existing { page.markDeleted() }
            }
        }
        applyOrder(draft.order, for: month)
        touch()
    }

    /// Puts the month's live pages in `ids` order (pages not listed follow,
    /// in their current order), then renumbers 0, 1, 2... Only pages whose
    /// place changed are touched.
    func applyOrder(_ ids: [UUID], for month: MonthKey) {
        guard !ids.isEmpty else { return }
        let rank = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        let ordered = pages(for: month).sorted { a, b in
            (rank[a.id] ?? Int.max, a.order) < (rank[b.id] ?? Int.max, b.order)
        }
        for (position, page) in ordered.enumerated() where page.order != position {
            page.order = position
            page.touch()
        }
    }
}

extension Notebook {
    /// Adds a page of `kind` to `month` at `index` among its live pages
    /// (0 is the start, `count` the end) and renumbers the rest, so the
    /// order stays a clean 0, 1, 2... Only pages whose place moved are
    /// touched, so little has to sync.
    @MainActor
    @discardableResult
    public func addPage(_ kind: PageKind, to month: MonthKey, at index: Int, in context: ModelContext) -> Page {
        var ordered = pages(for: month)
        let page = Page(kind: kind, month: month, order: 0, notebook: self)
        context.insert(page)
        ordered.insert(page, at: min(max(index, 0), ordered.count))
        for (position, item) in ordered.enumerated() where item.order != position {
            item.order = position
            if item !== page { item.touch() }
        }
        touch()
        return page
    }
}
