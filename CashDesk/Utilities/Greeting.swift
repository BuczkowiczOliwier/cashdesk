import Foundation

/// Time-of-day greeting for the dashboard.
enum Greeting {
    static func text(hour: Int, name: String) -> String {
        let base: String = switch hour {
        case 5..<12: "Dzień dobry"
        case 12..<18: "Miłego popołudnia"
        case 18..<23: "Dobry wieczór"
        default: "Pracujesz do późna"
        }
        let firstName = name.trimmed.split(separator: " ").first.map(String.init) ?? ""
        return firstName.isEmpty ? base : "\(base), \(firstName)"
    }

    /// „masz 3 zadania na dziś” / „na dziś wszystko zrobione”.
    static func tasksLine(dueCount: Int) -> String {
        dueCount == 0 ? "na dziś wszystko zrobione ✨" : "masz \(PolishPlural.tasks(dueCount)) na dziś"
    }
}
