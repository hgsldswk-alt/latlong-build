import SwiftUI
import UserNotifications

struct RemindersView: View {
    @EnvironmentObject private var model: AppModel
    @State private var time = Date().addingTimeInterval(2 * 3600)
    @State private var leads: Set<Int> = []
    @State private var pendingDate: Date?
    @State private var advancedEnabled = false

    private let center = UNUserNotificationCenter.current()
    private let prefix = "LatLong.captureReminder."

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("reminders.basic")).font(.headline)
                DatePicker(L.t("reminders.time"), selection: $time, in: Date()...)
                if let pendingDate {
                    Text(L.f("reminders.scheduled", pendingDate.formatted(date: .abbreviated, time: .shortened)))
                        .font(.footnote).foregroundStyle(D.muted)
                }
                Button(L.t("reminders.save")) { schedule(advanced: false, sample: false) }
                    .buttonStyle(FieldButtonStyle(primary: true)).disabled(model.reminderBusy)
                    .accessibilityIdentifier("reminders.save")
                if pendingDate != nil {
                    Button(L.t("reminders.remove"), role: .destructive) {
                        guard !model.reminderBusy else { return }
                        model.reminderBusy = true
                        Task {
                            let requests = await captureRequests()
                            center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier))
                            pendingDate = nil
                            model.reminderBusy = false
                        }
                    }
                    .buttonStyle(FieldButtonStyle()).disabled(model.reminderBusy)
                    .accessibilityIdentifier("reminders.remove")
                }
            }
            .panel()
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("premium.reminders")).font(.headline)
                Text(L.t("purchase.remindersBenefit")).font(.footnote).foregroundStyle(D.muted)
                if model.pro || advancedEnabled {
                    leadToggle(15, key: "reminders.lead15")
                    leadToggle(60, key: "reminders.lead60")
                    Button(L.t("reminders.saveAdvanced")) {
                        model.requestPremium(.reminders) { sample in schedule(advanced: true, sample: sample) }
                    }
                    .buttonStyle(FieldButtonStyle(primary: true)).disabled(model.reminderBusy || leads.isEmpty)
                    .accessibilityIdentifier("reminders.advancedSave")
                } else {
                    Button(L.t(model.hasUsedSample(.reminders) ? "purchase.title" : "reminders.configure")) {
                        if model.hasUsedSample(.reminders) { model.open(.paywall) }
                        else { advancedEnabled = true }
                    }
                    .buttonStyle(FieldButtonStyle()).disabled(model.reminderBusy)
                    .accessibilityIdentifier("reminders.configure")
                }
            }
            .panel(padding: 12)
        }
        .navigationTitle(L.t("reminders.title")).navigationBarTitleDisplayMode(.inline)
        .task(id: model.reminderBusy) {
            if !model.reminderBusy { await loadPendingDate() }
        }
    }

    private func leadToggle(_ minutes: Int, key: String) -> some View {
        Toggle(L.t(key), isOn: Binding(
            get: { leads.contains(minutes) },
            set: { if $0 { leads.insert(minutes) } else { leads.remove(minutes) } }
        ))
        .frame(minHeight: 44)
    }

    private func captureRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(prefix) }
    }

    private func loadPendingDate() async {
        let requests = await captureRequests()
        guard !Task.isCancelled else { return }
        pendingDate = requests
            .filter { $0.identifier.hasSuffix(".0") }
            .compactMap { ($0.trigger as? UNTimeIntervalNotificationTrigger)?.nextTriggerDate() }
            .max()
    }

    private func schedule(advanced: Bool, sample: Bool) {
        guard !model.reminderBusy else { return }
        let event = time
        let offsets = advanced ? [0] + leads.sorted() : [0]
        guard event.timeIntervalSinceNow > Double(offsets.max() ?? 0) * 60 else {
            model.notice = L.t("reminders.future")
            return
        }
        model.reminderBusy = true
        Task {
            defer { model.reminderBusy = false }
            let group = prefix + UUID().uuidString + "."
            let identifiers = offsets.map { group + String($0) }
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    model.notice = L.t("reminders.permission")
                    return
                }
                let old = await captureRequests()
                for (offset, id) in zip(offsets, identifiers) {
                    let interval = event.timeIntervalSinceNow - Double(offset) * 60
                    guard interval > 0 else { throw ReminderError.past }
                    let content = UNMutableNotificationContent()
                    content.title = L.t("reminders.title")
                    content.body = L.t("reminders.notification")
                    content.sound = .default
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                    try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                }
                center.removePendingNotificationRequests(withIdentifiers: old.map(\.identifier))
                pendingDate = event
                if sample {
                    model.recordSample(.reminders)
                    advancedEnabled = false
                }
                model.notice = L.t("reminders.saved")
            } catch {
                center.removePendingNotificationRequests(withIdentifiers: identifiers)
                model.notice = L.t(error is ReminderError ? "reminders.future" : "reminders.failed")
            }
        }
    }

    private enum ReminderError: Error { case past }
}
