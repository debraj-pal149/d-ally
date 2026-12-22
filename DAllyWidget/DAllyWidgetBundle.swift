import SwiftUI
import WidgetKit

@main
struct DAllyWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        if #available(iOS 26.0, *) {
            AlarmLiveActivity()
        }
    }
}
