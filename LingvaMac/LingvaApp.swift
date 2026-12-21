import SwiftUI

@main
struct LingvaApp: App {
    var body: some Scene {
        WindowGroup("Lingva") {
            ContentUnavailableView(
                "No Language Open",
                systemImage: "character.book.closed"
            )
            .frame(minWidth: 480, minHeight: 320)
        }
    }
}
