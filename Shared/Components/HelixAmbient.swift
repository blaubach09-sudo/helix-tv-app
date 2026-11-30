//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import BlurHashKit
import JellyfinAPI
import SwiftUI
import UIKit

/// Helix TV: Plex-style "ambient" color. The screen behind the rows / detail page washes
/// into the dominant color of the artwork you're on.
///
/// The color comes from the image's BlurHash (a ~30-character string the server already sends
/// with every item), so it costs no network and is ready before the artwork itself loads.
enum HelixAmbient {

    private static let cache: NSCache<NSString, UIColor> = {
        let cache = NSCache<NSString, UIColor>()
        cache.countLimit = 600
        return cache
    }()

    /// Background-ready tint for a BlurHash: hue kept, saturation and brightness tamed
    /// so white text always stays readable and nothing looks neon.
    static func tint(blurHash: String) -> Color? {
        let key = blurHash as NSString
        if let cached = cache.object(forKey: key) {
            return Color(uiColor: cached)
        }

        guard let image = UIImage(blurHash: blurHash, size: CGSize(width: 16, height: 9)),
              let raw = image.interestingColor()
        else { return nil }

        let toned = tone(UIColor(raw))
        cache.setObject(toned, forKey: key)
        return Color(uiColor: toned)
    }

    @MainActor
    static func tint(for poster: AnyPoster?) -> Color? {
        guard let poster else { return nil }

        // library items: use the DTO's blurhash table, which also carries the parent series'
        // backdrop hashes (an episode's own image sources don't)
        if let entry = poster._poster as? ItemEntry, let tint = tint(for: entry.snapshot) {
            return tint
        }

        for displayType in [PosterDisplayType.landscape, .portrait] {
            let sources = poster.imageSources(for: displayType, environment: .default)
            if let hash = sources.lazy.compactMap(\.blurHash).first, let tint = tint(blurHash: hash) {
                return tint
            }
        }
        return nil
    }

    static func tint(for item: BaseItemDto) -> Color? {
        // the big artwork first, like Plex (Bob's Burgers = red, White Collar = teal)
        let hashes = item.imageBlurHashes
        let backdropTag = item.backdropImageTags?.first ?? item.parentBackdropImageTags?.first
        if let backdropTag, let hash = hashes?[.backdrop]?[backdropTag], let tint = tint(blurHash: hash) {
            return tint
        }
        for type in [ImageType.backdrop, .thumb, .primary] {
            if let hash = hashes?[type]?.values.first, let tint = tint(blurHash: hash) {
                return tint
            }
        }
        return nil
    }

    private static func tone(_ color: UIColor) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return color
        }

        // near-grey art stays a neutral warm carbon instead of turning muddy
        let s = saturation < 0.12 ? saturation : min(max(saturation, 0.45), 0.8)
        let b = min(max(brightness, 0.32), 0.46)
        return UIColor(hue: hue, saturation: s, brightness: b, alpha: 1)
    }
}

/// The wash itself: carbon base, a soft pool of the tint from the top, fading back to carbon
/// toward the bottom so rows and text keep a calm, consistent backdrop.
struct HelixAmbientBackground: View {

    let tint: Color?

    @ContentBuilder
    var body: some View {
        let tint = tint ?? Color.helixSurface

        ZStack {
            Color.helixCarbon

            LinearGradient(
                stops: [
                    .init(color: tint, location: 0),
                    .init(color: tint.opacity(0.55), location: 0.4),
                    .init(color: Color.helixCarbon.opacity(0), location: 0.95),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [tint.opacity(0.65), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 1400
            )
            .blendMode(.screen)
            .opacity(0.5)
        }
        .ignoresSafeArea()
    }
}
