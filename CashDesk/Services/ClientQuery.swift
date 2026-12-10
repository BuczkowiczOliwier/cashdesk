import Foundation

/// Filter chips above the clients table.
enum ClientFilter: Hashable, Identifiable {
    case active
    case all
    case stage(PipelineStage)

    var id: String {
        switch self {
        case .active: "active"
        case .all: "all"
        case .stage(let stage): stage.rawValue
        }
    }

    var title: String {
        switch self {
        case .active: "Aktywni"
        case .all: "Wszyscy"
        case .stage(let stage): stage.title
        }
    }

    static var allFilters: [ClientFilter] {
        [.active, .all] + PipelineStage.allCases.map(ClientFilter.stage)
    }

    func includes(_ client: Client) -> Bool {
        switch self {
        case .active: client.stage.isActive
        case .all: true
        case .stage(let stage): client.stage == stage
        }
    }
}

/// Filtering and searching clients (company, person, city, industry, phone, e-mail, notes).
enum ClientQuery {
    static func apply(_ clients: [Client], filter: ClientFilter, search: String) -> [Client] {
        let tokens = searchTokens(search)
        return clients.filter { filter.includes($0) && matches($0, tokens: tokens) }
    }

    static func count(_ clients: [Client], filter: ClientFilter) -> Int {
        clients.reduce(0) { $0 + (filter.includes($1) ? 1 : 0) }
    }

    /// Every word of the query must appear somewhere (case- and diacritic-insensitive, so „lodz” finds „Łódź”).
    static func matches(_ client: Client, search: String) -> Bool {
        matches(client, tokens: searchTokens(search))
    }

    private static func matches(_ client: Client, tokens: [String]) -> Bool {
        guard !tokens.isEmpty else { return true }
        let haystack = normalize(client.searchableText)
        let digits = client.phone.filter(\.isNumber)
        return tokens.allSatisfy { token in
            haystack.contains(token) || (token.allSatisfy(\.isNumber) && digits.contains(token))
        }
    }

    static func searchTokens(_ search: String) -> [String] {
        normalize(search).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Formatters.locale)
            .replacingOccurrences(of: "ł", with: "l")
    }
}

extension Client {
    // Sort keys for the clients table (`KeyPathComparator` needs Comparable values).
    var stageOrder: Int { stage.order }
    var sourceTitle: String { source.title }
    var nextDateSortKey: Date { nextDate ?? .distantFuture }
}
