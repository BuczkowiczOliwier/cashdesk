import Foundation

/// `@AppStorage` keys and defaults – the only place where they are spelled out.
enum AppSettings {
    enum Key {
        static let ownerName = "ownerName"
        static let dailyGoal = "dailyGoal"
        static let morningHour = "morningHour"
        static let morningMinute = "morningMinute"
        static let theme = "theme"
        static let didSeedDefaults = "didSeedDefaults"
        static let didAskForNotifications = "didAskForNotifications"
        static let includeSignature = "includeSignature"
        /// Global sales arguments shown on every card in the calling mode.
        static let callScript = "callScript"
        /// UUID of the template sent after „Zainteresowany” (empty = the first „Oferta” template).
        static let callOfferTemplateID = "callOfferTemplateID"
    }

    enum Default {
        static let ownerName = ""
        static let dailyGoal = 10
        static let morningHour = 8
        static let morningMinute = 30
        static let callScript = DefaultContent.callScript
    }

    static var ownerName: String {
        UserDefaults.standard.string(forKey: Key.ownerName) ?? Default.ownerName
    }

    static var dailyGoal: Int {
        let value = UserDefaults.standard.integer(forKey: Key.dailyGoal)
        return value > 0 ? value : Default.dailyGoal
    }

    static var morningTime: (hour: Int, minute: Int) {
        let defaults = UserDefaults.standard
        let hour = defaults.object(forKey: Key.morningHour) as? Int ?? Default.morningHour
        let minute = defaults.object(forKey: Key.morningMinute) as? Int ?? Default.morningMinute
        return (hour, minute)
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Systemowy"
        case .light: "Jasny"
        case .dark: "Ciemny"
        }
    }
}
