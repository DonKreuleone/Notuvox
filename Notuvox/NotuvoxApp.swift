import SwiftUI

// Explicit wrapper alias also works with Command Line Tools without SwiftUI macro plugins.
typealias ViewState<Value> = SwiftUI.State<Value>

@main
struct NotuvoxApp: App {
    @ViewState<NoteStore> private var store = NoteStore()
    @ViewState<AudioController> private var audio = AudioController()
    var body: some Scene {
        WindowGroup {
            ContentView(store: store, audio: audio)
                .preferredColorScheme(.dark)
                .tint(Palette.emerald)
        }
    }
}
