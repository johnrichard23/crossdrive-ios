import DesignSystem
import SwiftUI

extension View {
    /// Shows `content` in a card that rises from the foot of the screen over a
    /// dimmed page, edge to edge and as tall as its content. iOS 26 only draws a
    /// system sheet edge to edge at full height, so this stands in for one.
    /// Swiping the grabber down, tapping the dimmed page or VoiceOver's escape closes it, unless
    /// `canClose` says no. `onDismiss` runs however the item is cleared.
    func bottomPanel<Item: Identifiable>(
        item: Binding<Item?>,
        canClose: @escaping (Item) -> Bool = { _ in true },
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (Item) -> some View
    ) -> some View {
        modifier(BottomPanelModifier(
            item: item,
            canClose: canClose,
            onDismiss: onDismiss,
            panel: content
        ))
    }
}

extension View {
    /// The same panel, shown while `isPresented` is true.
    func bottomPanel(
        isPresented: Binding<Bool>,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        bottomPanel(
            item: Binding<PanelFlag?>(
                get: { isPresented.wrappedValue ? PanelFlag() : nil },
                set: { isPresented.wrappedValue = $0 != nil }
            ),
            onDismiss: onDismiss,
            content: { _ in content() }
        )
    }
}

/// Stands in for an item when a panel is only on or off.
private struct PanelFlag: Identifiable {
    let id = 0
}

private struct BottomPanelModifier<Item: Identifiable, Panel: View>: ViewModifier {
    @Binding var item: Item?
    let canClose: (Item) -> Bool
    let onDismiss: () -> Void
    @ViewBuilder let panel: (Item) -> Panel

    @State private var dragOffset: CGFloat = 0
    /// The room under the card: the keyboard while it is up, or the home indicator.
    @State private var bottomInset: CGFloat = 0
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var radius: CGFloat {
        22
    }

    /// How far, or how far a flick would carry it, before letting go closes it.
    private static var closeDistance: CGFloat {
        120
    }

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(item != nil)
            .overlay {
                ZStack(alignment: .bottom) {
                    if let item {
                        Color.black.opacity(0.3)
                            .ignoresSafeArea()
                            .onTapGesture { close(item) }
                            .accessibilityHidden(true)
                            .transition(.opacity)
                        card(item)
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.safeAreaInsets.bottom
                            } action: {
                                bottomInset = $0
                            }
                            .transition(cardTransition)
                    }
                }
                .animation(DesignSystem.Motion.enter, value: item?.id)
            }
            .onChange(of: item?.id) { old, new in
                // Reset on the way in: on the way out the card leaves from where it was dragged.
                if new != nil {
                    dragOffset = 0
                }
                if old != nil, new == nil {
                    // A focused field would keep the closed card, and the keyboard, on screen.
                    // After this update, so the keyboard leaves with the card, not ahead of it.
                    Task {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder),
                            to: nil, from: nil, for: nil
                        )
                    }
                    onDismiss()
                }
            }
    }

    /// The keyboard lifts the card, so on its way out it also has to clear the
    /// keyboard's height, or it stops partway down the screen.
    private var cardTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .bottom),
            removal: .move(edge: .bottom).combined(with: .offset(y: bottomInset))
        )
    }

    private func card(_ item: Item) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Self.radius,
            topTrailingRadius: Self.radius
        )
        return VStack(spacing: 0) {
            // The drag lives on this strip only, so scrolling inside the card stays scrolling.
            Capsule()
                .fill(theme.separator)
                .frame(width: 36, height: 5)
                .padding(.top, 5)
                .frame(maxWidth: .infinity, minHeight: 20, alignment: .top)
                .contentShape(Rectangle())
                .gesture(drag(item))
                .accessibilityHidden(true)
            panel(item)
        }
        .clipShape(shape)
        // Under the home indicator too, so the card meets the screen's foot.
        .background { shape.fill(theme.background).ignoresSafeArea(edges: .bottom) }
        .offset(y: dragOffset)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close(item) }
    }

    private func drag(_ item: Item) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { dragOffset = max(0, $0.translation.height) }
            .onEnded { value in
                let distance = max(value.translation.height, value.predictedEndTranslation.height)
                if distance > Self.closeDistance, canClose(item) {
                    self.item = nil
                } else {
                    withAnimation(DesignSystem.Motion.enter) { dragOffset = 0 }
                }
            }
    }

    private func close(_ item: Item) {
        if canClose(item) {
            self.item = nil
        }
    }
}
