import DesignSystem
import SwiftUI

extension View {
    /// While offline, one amber note sits at the bottom, above the tab bar, and
    /// the content can scroll clear of it. On a screen with a pinned button,
    /// apply this before the button's `safeAreaInset` so the note sits above it.
    func offlineNote(
        _ text: Text = Text("You're offline. What you see may be out of date.")
    ) -> some View {
        modifier(OfflineNote(text: text))
    }
}

private struct OfflineNote: ViewModifier {
    let text: Text

    @Environment(\.isOnline) private var isOnline

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            ZStack {
                if !isOnline {
                    note.transition(.opacity)
                }
            }
            .animation(DesignSystem.Motion.enter, value: isOnline)
        }
    }

    private var note: some View {
        Label {
            text
        } icon: {
            DSIcon(.system("wifi.slash"), role: .subheadline)
                .foregroundStyle(CDColor.noteEdge)
        }
        .textRole(.subheadline)
        .foregroundStyle(CDColor.onNote)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CDColor.noteFill, in: DesignSystem.Radius.shape(14))
        // The edge keeps the note apart from white cards and pale photos.
        .overlay(DesignSystem.Radius.shape(14).strokeBorder(CDColor.noteEdge, lineWidth: 1.5))
        .screenMargins()
        .padding(.vertical, 8)
        // It stays on screen, so it stops growing before it crowds out the page.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Offline note") {
    ScrollView {
        Color.clear.frame(height: 400)
    }
    .offlineNote()
    .environment(\.isOnline, false)
    .theme(.crossdrive)
}
