//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

/// Helix TV: Plex-style info panel at the top of the home screen for the poster you're on —
/// logo (or title), episode name, "S12 • E12   Feb 27, 2022   22m   TV-PG", and a two-line description.
struct HelixHeroInfo<Logo: View>: View {

    let item: BaseItemDto
    @ContentBuilder
    let logo: Logo

    private var episodeTitle: String? {
        item.type == .episode ? item.name : nil
    }

    private var locator: String? {
        guard item.type == .episode, let season = item.parentIndexNumber, let episode = item.indexNumber else { return nil }

        return "S\(season) • E\(episode)"
    }

    private var date: String? {
        if item.type == .episode || item.type == .movie, let premiere = item.premiereDate {
            return premiere.formatted(date: .abbreviated, time: .omitted)
        }
        return item.productionYear.map(String.init)
    }

    private var runtime: String? {
        guard let ticks = item.runTimeTicks, ticks > 0 else { return nil }

        let minutes = Int((Double(ticks) / 10_000_000 / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    @ContentBuilder
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            logo
                .frame(maxWidth: 560, maxHeight: 84, alignment: .bottomLeading)

            if let episodeTitle {
                Text(episodeTitle)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }

            HStack(spacing: 22) {
                if let locator {
                    Text(locator)
                }
                if let date {
                    Text(date)
                }
                if let runtime {
                    Text(runtime)
                }
                if let rating = item.officialRating {
                    Text(rating)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .font(.callout)
            .fontWeight(.medium)
            .foregroundStyle(.white.opacity(0.85))

            if let overview = item.overview, overview.isNotEmpty {
                Text(overview)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(width: 1000, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .shadow(color: .black.opacity(0.35), radius: 12)
    }
}
