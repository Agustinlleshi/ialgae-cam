import SwiftUI

@main
struct MisuraCasaApp: App {
    @StateObject private var archivio = Archivio()

    var body: some Scene {
        WindowGroup {
            Home()
                .environmentObject(archivio)
                .tint(Stile.blu)
                .preferredColorScheme(.light)
        }
    }
}
