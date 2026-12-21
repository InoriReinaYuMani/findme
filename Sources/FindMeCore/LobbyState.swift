import Foundation

public struct LobbyState: Decodable, Sendable {
    public struct Person: Decodable, Identifiable, Sendable {
        public let id: String
        public let name: String
        public let pending: Bool
    }

    public struct Ticket: Decodable, Identifiable, Sendable {
        public let kind: String
        public let value: String
        public let until: Double
        public var id: String { value }
        public var expiry: Date { Date(timeIntervalSince1970: until / 1000) }
        public var url: URL? { URL(string: "findme-guest://join/" + value) }
    }

    public let state: String
    public let id: String?
    public let room: String?
    public let host: Bool?
    public let closed: Bool?
    public let review: Bool?
    public let tickets: [Ticket]?
    public let people: [Person]?

    public static func invitation(_ raw: String) -> String? {
        let prefix = "findme-guest://join/"
        guard raw.hasPrefix(prefix) else { return nil }
        let token = String(raw.dropFirst(prefix.count))
        guard token.utf8.count == 48, token.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { return nil }
        return token
    }
}
