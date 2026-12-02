import SwiftUI
import WidgetKit

@main
struct OnePercentWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        YearWidget()
        StreakWidget()
        FocusLiveActivity()
    }
}
