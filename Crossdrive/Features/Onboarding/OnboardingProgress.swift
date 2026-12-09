import DesignSystem
import SwiftUI

/// "1 of 3" over three bars: the ones up to this step are purple, the rest dark.
struct OnboardingProgress: View {
    let step: Int
    let count: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(step: Int, of count: Int) {
        self.step = step
        self.count = count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(step) of \(count)")
                .textRole(.footnote)
                .foregroundStyle(CDColor.onPineMuted)
            HStack(spacing: 6) {
                ForEach(0 ..< count, id: \.self) { bar in
                    Capsule()
                        .fill(bar < step ? CDColor.accentOnPine : CDColor.pineRing)
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : DesignSystem.Motion.enter, value: step)
    }
}
