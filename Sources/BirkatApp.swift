import SwiftUI

@main
struct BirkatApp: App {
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UITEST_RESET"] == "1" {
            for key in ["nusach", "zimun", "ten", "diaspora", "jerusalem", "textSize", "bookmark"] {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            CoverView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(Color.oliveText)
        }
    }
}
