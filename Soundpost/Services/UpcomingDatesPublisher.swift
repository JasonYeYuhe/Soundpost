import Foundation
import WidgetKit

/// Keeps the "Coming up" widget's file in step with the library (M26).
///
/// Called from `NotificationCoordinator.planAndReconcile`, which already runs whenever a
/// seal or an echo changes, whenever the app becomes active and after a remote change, so
/// the widget needs no trigger of its own. It writes, and asks the widget to redraw, only
/// when the dates differ from what the file holds.
@MainActor
struct UpcomingDatesPublisher {
    var fileURL: URL? = UpcomingDates.fileURL()
    var reload: () -> Void = { WidgetCenter.shared.reloadTimelines(ofKind: UpcomingDates.widgetKind) }

    func publish(_ capsules: [Capsule], now: Date) {
        guard let fileURL else { return }
        let nearest = UpcomingResurfaces.nearest(capsules, now: now, limit: UpcomingDates.limit)
        let dates = UpcomingDates(items: nearest.map {
            UpcomingDates.Item(date: $0.fireDate, kind: $0.kind == .seal ? .seal : .echo)
        })
        guard dates != UpcomingDates.read(from: fileURL) else { return }
        do {
            try dates.write(to: fileURL)
            reload()
        } catch {
            Diagnostics.notice("Could not write the widget's dates", code: (error as NSError).code)
        }
    }
}
