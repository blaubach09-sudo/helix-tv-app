//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import Defaults
import FactoryKit
import Foundation
import JellyfinAPI

struct DefaultContentGroupProvider: ContentGroupProvider {

    @Injected(\.currentUserSession)
    var userSession: UserSession?

    let displayTitle: String = L10n.home
    let id: String = "default-content-group-provider"

    var refreshRequests: AnyPublisher<ContentGroupRefreshRequest, Never> {
        userSession?.userLibraryChanges
            .map { ContentGroupRefreshRequest() }
            .eraseToAnyPublisher() ?? Combine.Empty().eraseToAnyPublisher()
    }

    func makeGroups(environment: Empty) async throws -> [any ContentGroup] {
        guard let userSession else { return [] }

        // Helix TV: on a cold launch use the saved library list so the home screen can paint at once;
        // the fresh list is fetched in the background and used from the next refresh on.
        let viewsCacheKey = "v1|views|\(userSession.user.id)"
        let allUserViews: [BaseItemDto]

        if !Self.didLoadUserViewsThisLaunch, let cached = HelixHomeCache.read([BaseItemDto].self, key: viewsCacheKey) {
            allUserViews = cached
            Task {
                if let fresh = try? await Self.fetchUserViews(userSession) {
                    HelixHomeCache.write(fresh, key: viewsCacheKey)
                    Self.didLoadUserViewsThisLaunch = true
                }
            }
        } else {
            allUserViews = try await Self.fetchUserViews(userSession)
            HelixHomeCache.write(allUserViews, key: viewsCacheKey)
            Self.didLoadUserViewsThisLaunch = true
        }

        let excludedLibraryIDs = userSession.userData.configuration?.latestItemsExcludes ?? []

        let resolvedUserViews = allUserViews
            .subtracting(excludedLibraryIDs, using: \.id)
            .intersecting(
                [
                    .homevideos,
                    .movies,
                    .musicvideos,
                    .tvshows,
                ],
                using: \.collectionType
            )

        return _makeGroups(userViews: resolvedUserViews)
    }

    /// Helix TV: wide episode stills on the TV; tall show posters on the phone so every row matches.
    /// Helix TV: vertical posters on every home row, both platforms (Plex does the same on Apple TV)
    private static var episodeRowDisplayType: PosterDisplayType {
        .portrait
    }

    private nonisolated(unsafe) static var didLoadUserViewsThisLaunch = false

    private static func fetchUserViews(_ userSession: UserSession) async throws -> [BaseItemDto] {
        let parameters = Paths.GetUserViewsParameters(userID: userSession.user.id)
        let userViews = try await userSession.send(Paths.getUserViews(parameters: parameters))
        return userViews.value.items ?? []
    }

    @ContentGroupBuilder
    private func _makeGroups(userViews: [BaseItemDto]) -> [any ContentGroup] {
        #if os(tvOS)
        let cinematicSelectionContentGroup = CinematicSelectionContentGroup(
            resumeLibrary: ResumeItemsLibrary(mediaTypes: [.video]),
            recentlyAddedLibrary: RecentlyAddedLibrary()
        )

        cinematicSelectionContentGroup
        #else
        // Helix TV: Continue Watching = in-progress + Next Up, like the TV hero (never empties)
        PosterGroup(
            id: "helix-continue-watching",
            library: ContinueWatchingLibrary(),
            posterDisplayType: .portrait, // Helix TV: phone home is all tall posters, like Plex
            _viewContext: .isInResume
        )
        #endif

        // Helix TV: newest unplayed episodes, ahead of Next Up
        PosterGroup(
            id: "helix-new-episodes",
            library: NewEpisodesLibrary(),
            posterDisplayType: Self.episodeRowDisplayType
        )

        // Helix TV: Next Up now lives inside Continue Watching on both platforms

        if Defaults[.Customization.Home.showRecentlyAdded] {
            #if os(tvOS)
            CinematicRecentlyAddedContentGroup(
                viewModel: cinematicSelectionContentGroup.viewModel
            )
            #else
            PosterGroup(
                library: ItemLibrary(
                    parent: BaseItemDto(name: L10n.recentlyAdded.localizedCapitalized),
                    filters: .init(
                        itemTypes: [.movie, .series],
                        sortBy: [.dateCreated],
                        sortOrder: [.descending]
                    )
                )
            )
            #endif
        }

        if Defaults[.Customization.Home.showRecentlyPlayed] {
            PosterGroup(
                library: ItemLibrary(
                    parent: BaseItemDto(name: L10n.recentlyPlayed.localizedCapitalized),
                    filters: .init(
                        itemTypes: [.movie, .series],
                        sortBy: [.datePlayed],
                        sortOrder: [.descending],
                        traits: [.isPlayed]
                    )
                )
            )
        }

        PosterGroup(
            id: "programs-recommended",
            library: RecommendedProgramsLibrary(),
            posterDisplayType: .landscape,
            posterSize: .small
        )

        userViews
            .map(LatestInLibrary.init)
            .map {
                PosterGroup(
                    library: $0,
                    posterDisplayType: Self.episodeRowDisplayType
                )
            }
    }
}
