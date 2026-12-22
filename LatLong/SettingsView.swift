import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Page {
            if !model.free {
                Button { model.open(.paywall) } label: {
                    PremiumHero(title: L.t(model.entitlement?.purchasedPro == true ? "purchase.owned" : "purchase.title"),
                                subtitle: status, compact: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.purchase")
                Button(L.t("purchase.restore")) { Task { await model.restore() } }
                    .buttonStyle(FieldButtonStyle()).disabled(model.purchasing)
                    .accessibilityIdentifier("settings.restore")
            }
            Button { model.open(.reminders) } label: {
                RowLabel(title: L.t("reminders.title"), subtitle: L.t("reminders.basic"))
                    .panel(padding: 12)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.reminders")
            themePicker
            Button { model.open(.importer) } label: {
                RowLabel(title: L.t("import.title"), subtitle: L.t("import.methods")).panel(padding: 12)
            }
            .buttonStyle(.plain).accessibilityIdentifier("settings.import")
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("help.locationTitle")).font(.headline)
                Text(L.t("help.location")).font(.footnote)
                Text(L.t("help.privacy")).font(.footnote)
            }
            .panel()
        }
        .navigationTitle(L.t("settings.title")).navigationBarTitleDisplayMode(.inline)
    }

    private var status: String {
        if model.legacyDaysRemaining > 0 { return L.f("purchase.legacyRemaining", model.legacyDaysRemaining) }
        return L.t("purchase.lifetime")
    }

    private var themePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("theme.title")).font(.headline)
            ForEach(AppTheme.allCases, id: \.rawValue) { choice in
                Button { model.selectTheme(choice) } label: {
                    HStack(spacing: 12) {
                        Circle().fill(choice.accent).frame(width: 20, height: 20).accessibilityHidden(true)
                        Text(choice.name)
                        Spacer()
                        if model.theme == choice {
                            Image(systemName: "checkmark").accessibilityHidden(true)
                        } else if choice != .teal && !model.pro {
                            Image(systemName: "lock").accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.theme == choice ? .isSelected : [])
                .accessibilityIdentifier("theme." + choice.rawValue)
            }
        }
        .panel(padding: 12)
    }
}
