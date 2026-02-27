import SwiftUI

struct ContentView: View {
    @State private var showIntro = true

    var body: some View {
        ZStack {
            BoardView()

            if showIntro {
                IntroView(showIntro: $showIntro)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }
}
