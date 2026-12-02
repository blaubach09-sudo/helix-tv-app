//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

extension SeriesEpisodeContentGroup {

    struct SeasonSelector: PresentationView {

        @Binding
        var selection: PagingLibraryViewModel<EpisodeLibrary>.ID?

        @FocusState
        private var focusedSeason: PagingLibraryViewModel<EpisodeLibrary>.ID?

        let seasons: [PagingLibraryViewModel<EpisodeLibrary>]
        let preferredSelection: PagingLibraryViewModel<EpisodeLibrary>.ID?

        private var selectedSeason: PagingLibraryViewModel<EpisodeLibrary>? {
            seasons.first { $0.id == selection }
        }

        /// Helix TV: a season page already lists every episode right below, so the heading is just a
        /// heading ("Season 12 · 22 episodes"), like Plex — it no longer opens a grid of identical posters.
        @ContentBuilder
        private func singleSeasonButton(
            _ season: PagingLibraryViewModel<EpisodeLibrary>
        ) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(season.library.parent.displayTitle)
                    .font(.title3)
                    .fontWeight(.semibold)

                if season.state == .content, season.elements.isNotEmpty {
                    Text(season.elements.count == 1 ? "1 episode" : "\(season.elements.count) episodes")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .edgePadding(.horizontal)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }

        @ContentBuilder
        var largeView: some View {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    SelectionTrack(
                        seasons,
                        selection: selection,
                        focus: $focusedSeason
                    ) { season in
                        // Helix TV: clicking a season tab switches the episode row in place (Plex),
                        // instead of opening a grid of identical season posters.
                        selection = season.id
                    }
                    .controlSize(.large)
                    .edgePadding(.horizontal)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .onAppear {
                    // Helix TV: open on the season being watched (Season 38), not on "Specials"
                    if let target = selection ?? preferredSelection {
                        proxy.scrollTo(target, anchor: .center)
                    }
                }
                .onChange(of: selection) { _, newValue in
                    if let newValue, focusedSeason == nil {
                        withAnimation { proxy.scrollTo(newValue, anchor: .center) }
                    }
                }
            }
            .focusSection()
            .defaultFocus(
                $focusedSeason,
                preferredSelection,
                priority: .userInitiated
            )
            .task(id: focusedSeason) {
                await selectSeasonAfterFocusDebounce(focusedSeason)
            }
        }

        private func selectSeasonAfterFocusDebounce(
            _ seasonID: PagingLibraryViewModel<EpisodeLibrary>.ID?
        ) async {
            guard let seasonID, seasonID != selection else { return }

            do {
                try await Task.sleep(for: .milliseconds(350))
            } catch {
                return
            }

            guard seasonID == focusedSeason,
                  seasonID != selection,
                  seasons.contains(where: { $0.id == seasonID })
            else { return }

            selection = seasonID
        }

        @ContentBuilder
        var standardView: some View {
            if seasons.count == 1, let season = seasons.first {
                singleSeasonButton(season)
            } else {
                Menu(
                    selectedSeason?.library.parent.displayTitle ?? L10n.episodes,
                    systemImage: "chevron.down"
                ) {
                    // Helix TV: no "All Episodes" grid — the list below already shows the season
                    Picker(L10n.seasons, selection: $selection) {
                        ForEach(seasons) { season in
                            Text(season.library.parent.displayTitle)
                                .tag(season.id)
                        }
                    }
                }
                .labelStyle(.trailingIcon)
                .buttonStyle(.capsule)
                .edgePadding(.horizontal)
            }
        }
    }
}
