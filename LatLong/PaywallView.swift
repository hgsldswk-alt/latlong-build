import SwiftUI

struct PremiumHero: View {
    let title: String
    let subtitle: String
    var compact = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.fieldAccent) private var accent

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 8) {
                if compact {
                    Text(title).font(.title3.bold())
                } else {
                    Text(title).font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("paywall.title")
                }
                Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.92))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "globe.europe.africa")
                    .font(.system(size: compact ? 38 : 66, weight: .light))
                    .foregroundStyle(.white.opacity(0.82))
                    .padding(.trailing, 8)
                    .padding(.bottom, 6)
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: compact ? 19 : 30))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(D.ink, D.amber)
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(.white)
        .padding(compact ? 16 : 20)
        .background {
            LinearGradient(colors: [D.ink, accent], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: D.ink.opacity(0.08), radius: 12, x: 0, y: 4)
    }
}

struct PaywallView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize

    private var owned: Bool { model.entitlement?.purchasedPro == true }

    var body: some View {
        Page(paper: D.premiumPaper) {
            PremiumHero(title: L.t("purchase.title"), subtitle: L.t("purchase.hero"))
            if owned {
                Label(L.t("purchase.owned"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.bold()).foregroundStyle(D.teal)
                    .panel(tint: D.pale)
            } else if model.legacyDaysRemaining > 0 {
                Text(L.f("purchase.legacyRemaining", model.legacyDaysRemaining))
                    .font(.footnote.weight(.semibold))
                    .panel(tint: D.pale, padding: 12)
            }
            benefits
            comparison
            if typeSize.isAccessibilitySize { purchaseControls }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize { purchaseControls }
        }
        .task { await model.loadProducts() }
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconRow(symbol: "square.and.arrow.up", tint: D.teal,
                    title: L.t("premium.export"), subtitle: L.t("purchase.exportBenefit"))
            IconRow(symbol: "map", tint: AppTheme.navy.accent,
                    title: L.t("purchase.projects"), subtitle: L.t("purchase.projectsBenefit"))
            IconRow(symbol: "chart.bar.xaxis", tint: AppTheme.moss.accent,
                    title: L.t("premium.statistics"), subtitle: L.t("purchase.statisticsBenefit"))
            IconRow(symbol: "bell", tint: D.amberInk,
                    title: L.t("premium.reminders"), subtitle: L.t("purchase.remindersBenefit"))
            IconRow(symbol: "paintpalette", tint: AppTheme.navy.accent,
                    title: L.t("theme.title"), subtitle: L.t("purchase.themeBenefit"))
        }
        .panel()
        .shadow(color: D.ink.opacity(0.06), radius: 12, x: 0, y: 4)
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text(L.t("purchase.freeTitle")).font(.headline)
                Text(L.t("purchase.premiumTitle")).font(.headline).foregroundStyle(D.teal)
            }
            Divider()
            GridRow {
                Text(L.f("purchase.freePoints", Library.freePointLimit))
                Text(L.t("purchase.unlimited"))
            }
            GridRow {
                Text(L.t("purchase.recent"))
                Text(L.t("premium.history"))
            }
            GridRow {
                Text(L.t("purchase.singlePin"))
                Text(L.t("purchase.unlimitedPins"))
            }
            GridRow {
                Text(L.t("reminders.basic"))
                Text(L.t("premium.reminders"))
            }
        }
        .font(.footnote)
        .panel(tint: D.pale)
        .accessibilityIdentifier("paywall.comparison")
    }

    private var purchaseControls: some View {
        VStack(spacing: 5) {
            if !owned {
                Button {
                    Task { await model.purchase() }
                } label: {
                    VStack(spacing: 3) {
                        Label(model.proPrice.map { L.f("purchase.buyPrice", $0) } ??
                              L.t(model.loadingProducts ? "purchase.loading" : "purchase.priceUnavailable"),
                              systemImage: "lock.open")
                        Text(L.t("purchase.lifetime")).font(.caption)
                    }
                }
                .buttonStyle(FieldButtonStyle(primary: true))
                .disabled(model.proPrice == nil || model.purchasing)
                .accessibilityIdentifier("paywall.buy")
                if model.proPrice == nil && !model.loadingProducts && !model.testing {
                    Button(L.t("purchase.retry")) { Task { await model.loadProducts() } }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("paywall.retry")
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { purchaseFootnote }
                VStack(spacing: 2) { purchaseFootnote }
            }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .frame(maxWidth: .infinity)
        .background(D.premiumPaper)
    }

    @ViewBuilder private var purchaseFootnote: some View {
        Text(L.t("purchase.noAds")).font(.footnote).foregroundStyle(D.muted)
        Button(L.t("purchase.restore")) { Task { await model.restore() } }
            .font(.footnote.weight(.semibold)).frame(minHeight: 44)
            .disabled(model.purchasing)
            .accessibilityIdentifier("paywall.restore")
    }
}
