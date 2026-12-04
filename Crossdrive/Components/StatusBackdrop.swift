import DesignSystem
import SwiftUI

/// A frosted bar behind the clock, the battery and the floating buttons once
/// text scrolls under them, so the text never runs under a button.
struct StatusBackdrop: View {
    let rowHeight: CGFloat

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(.regularMaterial)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(theme.separator).frame(height: 1)
                }
                .frame(height: proxy.safeAreaInsets.top + rowHeight)
                .ignoresSafeArea(edges: .top)
        }
        .frame(height: 0)
        .transition(.opacity)
    }
}

extension View {
    /// Turns `flag` on once the scroll offset passes `offset`. iOS 18 reads the
    /// offset from the scroll view itself. iOS 17 reads it from a marker at the
    /// top of the content (`ScrollOffsetMarker`), and only sets the flag when it
    /// crosses the line, not on every frame.
    @ViewBuilder
    func statusBackdropOnScroll(_ flag: Binding<Bool>, after offset: CGFloat) -> some View {
        if #available(iOS 18, *) {
            onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y > offset
            } action: { _, isPast in
                withAnimation(DesignSystem.Motion.enter) { flag.wrappedValue = isPast }
            }
        } else {
            coordinateSpace(name: ScrollOffsetMarker.space)
                .onPreferenceChange(ScrollOffsetMarker.Key.self) { scrolled in
                    let isPast = scrolled > offset
                    if flag.wrappedValue != isPast {
                        flag.wrappedValue = isPast
                    }
                }
        }
    }
}

/// A zero-height marker at the top of the scroll content that reports how far
/// the page has scrolled. Needed only before iOS 18.
struct ScrollOffsetMarker: View {
    static let space = "statusScroll"

    struct Key: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = nextValue()
        }
    }

    var body: some View {
        if #available(iOS 18, *) {
            EmptyView()
        } else {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: Key.self,
                    value: -proxy.frame(in: .named(Self.space)).minY
                )
            }
            .frame(height: 0)
        }
    }
}
