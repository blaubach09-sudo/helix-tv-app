//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

#if os(tvOS)
import Defaults
import SwiftUI

/// Helix TV: Plex-style background. The whole screen washes into the color of the focused
/// poster: clean color only, no photo behind the rows.
struct FocusedPosterCinematicBackgroundView: View {

    private struct Ambient: Hashable {

        let tint: Color?
    }

    @Default(.Customization.Library.cinematicBackground)
    private var isCinematicBackgroundEnabled

    @FocusedValue(\.focusedPoster)
    private var focusedPoster

    @State
    private var lastAmbient = Ambient(tint: nil)

    @ContentBuilder
    var body: some View {
        FadeContentTransitionView(
            item: lastAmbient,
            duration: 0.6,
            debounce: 0.3
        ) { ambient in
            HelixAmbientBackground(tint: isCinematicBackgroundEnabled ? ambient.tint : nil)
        }
        .ignoresSafeArea()
        .onChange(of: focusedPoster, initial: true) { _, poster in
            // keep the last color while focus passes over non-poster controls (tabs, buttons)
            guard let poster else { return }

            lastAmbient = Ambient(tint: HelixAmbient.tint(for: poster))
        }
    }
}
#endif
