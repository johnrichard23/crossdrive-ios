import DesignSystem
import SwiftUI

/// The Receipt row on "Pay for the trip": what is added, and Add or Change.
struct PaymentReceiptRow: View {
    let viewModel: PayTripViewModel
    let onAdd: () -> Void

    @Environment(\.theme) private var theme

    private var hasReceipt: Bool {
        viewModel.receipt != nil
    }

    var body: some View {
        HStack(spacing: 10) {
            if hasReceipt {
                receiptTile
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Receipt").textRole(.footnote).foregroundStyle(CDColor.captionMuted)
                if let receipt = viewModel.receipt {
                    Text(receipt.kind == .pdf ? receipt.fileName : String(localized: "Added"))
                        .textRole(.subheadline, emphasized: true)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Text("Needed before you send it")
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
            Spacer()
            Button(action: onAdd) {
                Text(hasReceipt ? LocalizedStringKey("Change") : "Add")
            }
            .registrationLink()
            .disabled(viewModel.isAddingReceipt || viewModel.isSending)
            .accessibilityLabel(Text(hasReceipt ? "Change the receipt" : "Add a receipt"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, hasReceipt ? 8 : 10)
        .dsLoading(viewModel.isAddingReceipt)
    }

    /// A small picture of the screenshot, or a page marked PDF.
    private var receiptTile: some View {
        Group {
            if let preview = viewModel.receiptPreview {
                Image(uiImage: preview).resizable().scaledToFill()
            } else {
                Text(verbatim: "PDF")
                    .textRole(.caption2, emphasized: true)
                    .foregroundStyle(theme.destructive)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 6)
            }
        }
        .frame(width: 36, height: 46)
        .background(theme.surface)
        .clipShape(DesignSystem.Radius.shape(6))
        .overlay { DesignSystem.Radius.shape(6).strokeBorder(theme.border, lineWidth: 1) }
        .accessibilityHidden(true)
    }
}
