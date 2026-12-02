//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CollectionHStack
import JellyfinAPI
import SwiftUI

// TODO: tvOS black background if not enhanced?

extension ItemView {

    struct ContentGroupScrollView: View {

        @Environment(\.frameForParentView)
        private var frameForParentView

        @AdaptiveLayout
        private var viewLayout

        @EnvironmentObject
        private var focusCoordinator: FocusCoordinator

        @ObservedObject
        var provider: ItemContentGroupProvider

        let groups: [any ContentGroup]
        let isEnhanced: Bool

        private var isHeaderFocused: Bool {
            focusCoordinator.lastFocusedIDs.contains(Component.header)
        }

        private var backgroundImageItem: BaseItemDto {
            if provider.item.type == .person || provider.item.type == .musicArtist,
               let randomItem = provider.randomBackdropItem {
                randomItem
            } else {
                provider.item
            }
        }

        /// Helix TV: Plex-style page. The backdrop sits behind the title with a soft dark fade on the
        /// left (so the description reads cleanly), and fades out into one smooth color taken from
        /// the artwork. Scrolling down to episodes/cast leaves just that clean color.
        @ContentBuilder
        private var background: some View {
            ZStack {
                HelixAmbientBackground(tint: HelixAmbient.tint(for: backgroundImageItem))

                AlternateLayoutView {
                    Color.clear
                } content: {
                    ImageView(backgroundImageItem.imageSources(
                        for: .landscape,
                        environment: .init(maxWidth: 1920)
                    ))
                    .placeholder { _ in EmptyView() }
                    .failure { EmptyView() }
                    .aspectRatio(contentMode: .fill)
                }
                .overlay {
                    // left + lower scrim: title, buttons and description sit on calm dark art
                    LinearGradient(
                        stops: [
                            .init(color: Color.helixCarbon.opacity(0.85), location: 0),
                            .init(color: Color.helixCarbon.opacity(0.55), location: 0.5),
                            .init(color: .clear, location: 0.85),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.2),
                            .init(color: Color.helixCarbon.opacity(0.6), location: 0.7),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.45),
                            .init(color: .clear, location: 0.92),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .opacity(isHeaderFocused ? 1 : 0)
            }
            .accessibilityHidden(true)
            .animation(.easeInOut(duration: 0.45), value: isHeaderFocused)
        }

        @ContentBuilder
        private var scrollView: some View {
            ScrollView {
                ContentGroupVStack(groups: groups)
                    .edgePadding(.bottom)
                    .padding(.top, isEnhanced ? 0 : (frameForParentView[.tabView]?.safeAreaInsets.top ?? 0))
            }
        }

        @ContentBuilder
        var body: some View {
            ZStack {
                if viewLayout.isLarge, isEnhanced {
                    background
                        .ignoresSafeArea()
                } else if viewLayout.isLarge {
                    // Helix TV: episode/season pages get the same clean color wash instead of
                    // the system's see-through blur of whatever was behind them.
                    HelixAmbientBackground(tint: HelixAmbient.tint(for: backgroundImageItem))
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                }

                Group {
                    #if os(tvOS)
                    CollectionHStackFocusScope {
                        scrollView
                            .scrollClipDisabled()
                    }
                    #else
                    scrollView
                    #endif
                }
                .trackingFrame(for: .scrollView)
                .ignoresSafeArea(.container, edges: viewLayout.value(standard: [], large: isEnhanced ? .all : [.horizontal, .top]))
                .scrollIndicators(.hidden)
            }
        }
    }
}
