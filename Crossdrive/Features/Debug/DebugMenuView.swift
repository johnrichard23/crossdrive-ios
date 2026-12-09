#if DEBUG || STAGING
    import DataLayer
    import DesignSystem
    import SwiftUI

    /// What a developer or tester needs without Xcode: how the app is
    /// configured, the session, the connection, and a way to try a link or a
    /// notification tap. Built into Debug and Staging builds only.
    struct DebugMenuView: View {
        let coordinator: AppCoordinator

        private var container: DependencyContainer {
            coordinator.container
        }

        private var scheme: String {
            DeepLinkRouter().scheme
        }

        var body: some View {
            List {
                Section {
                    row("Accounts", value: String(describing: container.features.authentication))
                    row("Onboarding", value: container.features.onboarding ? "on" : "off")
                    row(
                        "Onboarding placement",
                        value: String(describing: container.features.onboardingPlacement)
                    )
                } header: {
                    DSSectionHeader("Launch settings")
                } footer: {
                    Text(
                        "Change them for one run with launch arguments, for example -feature-auth required."
                    )
                }
                .dsListRows()

                Section {
                    row(
                        "Signed in as",
                        value: coordinator.session.user?.name ?? coordinator.session.user?.id ?? "nobody (guest)"
                    )
                    row("Connection", value: coordinator.isOnline ? "online" : "offline")
                } header: {
                    DSSectionHeader("State")
                }
                .dsListRows()

                Section {
                    Button("Open a trip as a link (stub)") { open("\(scheme)://trips/behia-going") }
                    Button("Simulate a notification tap (stub trip)") {
                        coordinator.handlePushTap(link: "\(scheme)://trips/behia-going")
                    }
                } header: {
                    DSSectionHeader("Links and notifications")
                }
                .dsListRows()
            }
            .dsList()
            .navigationTitle("Debug menu")
            .navigationBarTitleDisplayMode(.inline)
        }

        private func row(_ title: LocalizedStringKey, value: String) -> some View {
            LabeledContent {
                Text(verbatim: value).textRole(.body)
            } label: {
                Text(title).textRole(.body)
            }
        }

        private func open(_ text: String) {
            if let url = URL(string: text) {
                coordinator.handle(url: url)
            }
        }
    }
#endif
