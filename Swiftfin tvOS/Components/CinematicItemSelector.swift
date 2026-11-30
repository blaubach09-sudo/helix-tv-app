//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

struct CinematicItemSelector<Item: Poster, TopContent: View>: View {

    @Environment(\.frameForParentView)
    private var frameForParentView

    @FocusState
    private var isSectionFocused

    @FocusedValue(\.focusedPoster)
    private var focusedPoster

    @State
    private var selectedPoster: AnyPoster?

    private let action: (Item) -> Void
    private let items: [Item]
    private let title: String?
    private let topContent: (Item) -> TopContent

    init(
        items: [Item],
        title: String? = nil,
        action: @escaping (Item) -> Void,
        @ContentBuilder topContent: @escaping (Item) -> TopContent
    ) {
        self.items = items
        self.title = title
        self.action = action
        self.topContent = topContent
    }

    private var parentFrame: CGRect {
        frameForParentView[.scrollView, default: .zero].frame
    }

    private var resolvedSelectedPoster: AnyPoster? {
        selectedPoster ?? items.first.map { AnyPoster($0) }
    }

    private var selectedItem: Item? {
        resolvedSelectedPoster?._poster as? Item
    }

    private func updateSelectedPoster() {
        guard isSectionFocused, let focusedPoster else { return }

        selectedPoster = focusedPoster
    }

    @ContentBuilder
    var body: some View {
        CinematicContentGroupContainer {
            VStack(alignment: .leading, spacing: 10) {
                if let selectedItem {
                    topContent(selectedItem)
                        .id(selectedItem.hashValue)
                        .transition(.opacity)
                }

                if let title {
                    // Helix TV: same heading style as every other row (Plex)
                    Text(title)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .edgePadding(.horizontal)
                        .padding(.top, 8)
                }

                // TODO: fix intrinsic content sizing without frame
                // Helix TV: vertical posters with progress bars, like Plex's Continue Watching
                PosterHStack(
                    elements: items,
                    displayType: .portrait,
                    size: .medium
                ) { item, _ in
                    action(item)
                }
                .frame(height: 440)
            }
        }
        .background(alignment: .topTrailing) {
            // Helix TV: Plex-style art — rests top-right and fades left/down into the ambient color
            FadeContentTransitionView(
                item: resolvedSelectedPoster,
                duration: 0.5,
                debounce: 0.3
            ) { item in
                ImageView(item?.imageSources(for: .landscape, environment: .init(viewContext: .isBackdrop)) ?? [])
                    .placeholder { _ in EmptyView() }
                    .failure { EmptyView() }
                    .aspectRatio(16 / 9, contentMode: .fill)
            }
            .frame(width: 1920 * 0.68, height: 1920 * 0.68 * 9 / 16)
            .clipped()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.75), location: 0.45),
                        .init(color: .black, location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .mask(
                    LinearGradient(
                        stops: [.init(color: .black, location: 0.4), .init(color: .clear, location: 1)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .opacity(0.55)
            .ignoresSafeArea()
        }
        .onChange(of: focusedPoster) {
            updateSelectedPoster()
        }
        .onChange(of: isSectionFocused) {
            updateSelectedPoster()
        }
        .focusSection()
        .focused($isSectionFocused)
    }
}

extension CinematicItemSelector where TopContent == EmptyView {

    init(
        items: [Item],
        action: @escaping (Item) -> Void = { _ in }
    ) {
        self.init(
            items: items,
            action: action
        ) { _ in
            EmptyView()
        }
    }
}
