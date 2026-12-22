import Foundation

struct Entitlement: Codable, Equatable, Sendable {
    static let legacyTrialDays = 30

    var firstOpen: Date
    var proStartedAt: Date?
    var trialClaimedAt: Date?
    var purchasedPro = false
    var latestSeen: Date?
    var proVerifiedAt: Date?
    var trialVerifiedAt: Date?
    var trialDays: Int

    init(firstOpen: Date, proStartedAt: Date? = nil, purchasedPro: Bool = false, trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.proStartedAt = proStartedAt
        self.purchasedPro = purchasedPro
        self.trialDays = trialDays
    }

    enum CodingKeys: String, CodingKey {
        case firstOpen, proStartedAt, trialClaimedAt, purchasedPro, latestSeen, proVerifiedAt, trialVerifiedAt, trialDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        purchasedPro = try values.decodeIfPresent(Bool.self, forKey: .purchasedPro) ?? false
        latestSeen = try values.decodeIfPresent(Date.self, forKey: .latestSeen)
        proVerifiedAt = try values.decodeIfPresent(Date.self, forKey: .proVerifiedAt)
        trialVerifiedAt = try values.decodeIfPresent(Date.self, forKey: .trialVerifiedAt)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
    }

    var trialStart: Date {
        let local = proStartedAt ?? firstOpen
        return trialClaimedAt.map { min(local, $0) } ?? local
    }
    private var effectiveTrialDays: Int { trialClaimedAt == nil ? trialDays : max(trialDays, Self.legacyTrialDays) }
    var isLegacy: Bool { effectiveTrialDays > 0 }
    var trialEnd: Date { trialStart.addingTimeInterval(Double(effectiveTrialDays) * 86_400) }

    func effectiveDate(_ now: Date) -> Date { max(now, latestSeen ?? now) }

    func hasPro(at now: Date, free: Bool = Launch.isFree) -> Bool {
        let time = effectiveDate(now)
        return free || purchasedPro || (isLegacy && time >= trialStart && time < trialEnd)
    }

    func remainingDays(at now: Date) -> Int {
        guard isLegacy else { return 0 }
        let seconds = trialEnd.timeIntervalSince(max(effectiveDate(now), trialStart))
        return max(0, Int(ceil(seconds / 86_400)))
    }

    mutating func beginPaidVersion(at date: Date, free: Bool) {
        if !free && proStartedAt == nil { proStartedAt = date }
        latestSeen = effectiveDate(date)
    }

    mutating func apply(_ receipt: PurchaseReceipt) {
        switch receipt.kind {
        case .pro:
            guard proVerifiedAt.map({ receipt.signedAt >= $0 }) ?? true else { return }
            proVerifiedAt = receipt.signedAt
            purchasedPro = !receipt.revoked
        case .trial:
            guard trialVerifiedAt.map({ receipt.signedAt >= $0 }) ?? true else { return }
            trialVerifiedAt = receipt.signedAt
            trialClaimedAt = receipt.revoked ? nil : receipt.originalDate
        }
    }
}

struct PurchaseReceipt: Sendable {
    enum Kind: Sendable { case pro, trial }
    let kind: Kind
    let originalDate: Date
    let signedAt: Date
    let revoked: Bool
}
