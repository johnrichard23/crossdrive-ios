import DesignSystem
import SwiftUI

/// The sign-in sheet: a stack of steps over the email step. Cancel is on every
/// step; back returns one step.
struct EntryView: View {
    @State private var viewModel: EntryViewModel
    private let onCancel: () -> Void

    /// Each step's measured height; `nil` is the email step at the root.
    @State private var heights: [EntryViewModel.Step?: CGFloat] = [:]
    @State private var isMeasured = false

    @Environment(\.theme) private var theme
    @Environment(\.displayScale) private var displayScale

    init(viewModel: EntryViewModel, onCancel: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onCancel = onCancel
    }

    var body: some View {
        if viewModel.isGiving {
            // Inside the giving sheet, sign-in fills it.
            steps
                .background(theme.background)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(22)
        } else {
            // In a bottom panel, as tall as the step on top.
            // Nothing shows until the first step is measured, and that first
            // height lands without an animation, so the card never opens tall.
            steps
                .frame(maxHeight: panelHeight ?? 0)
                .animation(isMeasured ? DesignSystem.Motion.enter : nil, value: panelHeight)
                .onChange(of: panelHeight) { isMeasured = panelHeight != nil }
        }
    }

    private var steps: some View {
        NavigationStack(path: $viewModel.path) {
            EntryEmailStep(viewModel: viewModel, onCancel: onCancel) { heights[nil] = $0 }
                .navigationDestination(for: EntryViewModel.Step.self) { step in
                    let onHeight: (CGFloat) -> Void = { heights[step] = $0 }
                    switch step {
                    case .password:
                        EntryPasswordStep(
                            viewModel: viewModel,
                            onCancel: onCancel,
                            onHeight: onHeight
                        )
                    case .create:
                        EntryCreateStep(
                            viewModel: viewModel,
                            onCancel: onCancel,
                            onHeight: onHeight
                        )
                    case .checkEmail:
                        EntryCheckEmailStep(
                            viewModel: viewModel, onCancel: onCancel, onHeight: onHeight
                        )
                    case .reset:
                        EntryResetStep(viewModel: viewModel, onCancel: onCancel, onHeight: onHeight)
                    }
                }
        }
        .task { await viewModel.loadTripImage(scale: displayScale) }
        .privacyCover()
    }

    /// The card fits the step on top. A step not yet measured keeps the email
    /// step's height, so the card does not jump for a frame. A step taller than
    /// the room left scrolls.
    private var panelHeight: CGFloat? {
        guard let height = heights[viewModel.path.last] ?? heights[nil], height > 0 else {
            return nil
        }
        return height
    }
}

/// The frame every step shares: scrolling content, Cancel on the right, an
/// optional back button that names the step before.
struct EntryScaffold<Content: View>: View {
    var back: LocalizedStringKey?
    /// The field being typed in; the page scrolls it above the keyboard.
    var focusedID: String?
    /// Reports the page's height with the navigation bar above it.
    var onHeight: ((CGFloat) -> Void)?
    let onCancel: () -> Void
    @ViewBuilder var content: Content

    @State private var contentHeight: CGFloat = 0
    @State private var topInset: CGFloat = 0

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    contentHeight = $0
                    onHeight?(contentHeight + topInset)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: {
                topInset = $0
                onHeight?(contentHeight + topInset)
            }
            .task(id: focusedID) {
                guard let focusedID else { return }
                // Let the keyboard finish rising, then bring the field into the space left.
                // A newer focus cancels this wait; don't scroll to the old field then.
                guard await (try? Task.sleep(for: .milliseconds(300))) != nil else { return }
                withAnimation(DesignSystem.Motion.enter) {
                    proxy.scrollTo(focusedID, anchor: .center)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            backItem
            cancelItem
        }
    }

    /// Plain text with a chevron, as the sheet draws it; iOS 26 would show only a glass circle.
    @ToolbarContentBuilder private var backItem: some ToolbarContent {
        if let back {
            if #available(iOS 26.0, *) {
                // With the glass hidden the bar still insets the label; pull it
                // onto the page's edge.
                ToolbarItem(placement: .topBarLeading) { backButton(back).padding(.leading, -6) }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarLeading) { backButton(back) }
            }
        }
    }

    private func backButton(_ title: LocalizedStringKey) -> some View {
        Button { dismiss() } label: {
            HStack(spacing: 2) {
                Image(systemName: "chevron.left").fontWeight(.semibold)
                Text(title)
            }
        }
        .accessibilityLabel(Text("Back"))
    }

    /// Plain text on the right, as the sheet draws it; iOS 26 would put it in a glass capsule.
    @ToolbarContentBuilder private var cancelItem: some ToolbarContent {
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Cancel", action: onCancel).padding(.trailing, -11)
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarTrailing) { Button("Cancel", action: onCancel) }
        }
    }
}
