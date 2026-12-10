import AppKit
import SwiftUI
import UserNotifications

struct GeneralSettingsTab: View {
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName
    @AppStorage(AppSettings.Key.dailyGoal) private var dailyGoal = AppSettings.Default.dailyGoal
    @AppStorage(AppSettings.Key.morningHour) private var morningHour = AppSettings.Default.morningHour
    @AppStorage(AppSettings.Key.morningMinute) private var morningMinute = AppSettings.Default.morningMinute
    @AppStorage(AppSettings.Key.theme) private var themeRaw = AppTheme.system.rawValue
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        Form {
            Section("Ty") {
                TextField("Imię i nazwisko", text: $ownerName, prompt: Text("np. Jan Kowalski"))
                Text("Podpis w szablonach – zmienna {moje_imie}.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Cel i przypomnienia") {
                Stepper(value: $dailyGoal, in: 1...100) {
                    LabeledContent("Dzienny cel kontaktów") {
                        Text("\(dailyGoal) \(PolishPlural.contacts(dailyGoal))").monospacedDigit()
                    }
                }
                DatePicker("Poranne powiadomienie", selection: morningTime, displayedComponents: .hourAndMinute)
                    .environment(\.locale, Formatters.locale)
                LabeledContent("Powiadomienia") {
                    notificationControl
                }
            }

            Section("Wygląd") {
                Picker("Motyw", selection: $themeRaw) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
        .task { notificationStatus = await NotificationService.shared.authorizationStatus() }
    }

    private var morningTime: Binding<Date> {
        Binding(
            get: { Calendar.current.at(hour: morningHour, minute: morningMinute, on: .now) },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                morningHour = parts.hour ?? AppSettings.Default.morningHour
                morningMinute = parts.minute ?? 0
            }
        )
    }

    @ViewBuilder
    private var notificationControl: some View {
        switch notificationStatus {
        case .authorized, .provisional:
            Label("Włączone", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.paid)
        case .denied:
            Button("Otwórz Ustawienia systemowe") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                    NSWorkspace.shared.open(url)
                }
            }
        default:
            Button("Włącz") {
                Task {
                    await NotificationService.shared.requestAuthorization()
                    notificationStatus = await NotificationService.shared.authorizationStatus()
                }
            }
        }
    }
}
