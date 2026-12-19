import Foundation

public enum SharingError: Error {
    case inactiveSession
    case invalidLocation
}

/// A remote implementation must authenticate the caller and authorize room membership.
public protocol SharingStore: Sendable {
    func begin(in room: Room) async throws -> UUID
    func publish(_ location: SharedLocation, session: UUID) async throws
    func snapshot(session: UUID) async throws -> [SharedLocation]
    func end(session: UUID) async throws
}

public actor LocalSharingStore: SharingStore {
    private var rooms: [UUID: String] = [:]
    private var latest: [UUID: SharedLocation] = [:]

    public init() {}

    public func begin(in room: Room) -> UUID {
        let token = UUID()
        rooms[token] = room.id
        return token
    }

    public func publish(_ location: SharedLocation, session: UUID) throws {
        guard rooms[session] != nil else { throw SharingError.inactiveSession }
        guard (-90...90).contains(location.latitude), (-180...180).contains(location.longitude) else {
            throw SharingError.invalidLocation
        }
        latest[session] = location
    }

    public func snapshot(session: UUID) throws -> [SharedLocation] {
        guard let room = rooms[session] else { throw SharingError.inactiveSession }
        return latest.compactMap { rooms[$0.key] == room ? $0.value : nil }
    }

    public func end(session: UUID) {
        rooms[session] = nil
        latest[session] = nil
    }
}

public struct SharingIntent {
    public private(set) var generation: UUID?

    public init() {}

    public mutating func start() {
        generation = UUID()
    }

    public mutating func stop() {
        generation = nil
    }

    public func accepts(_ request: UUID) -> Bool {
        generation == request
    }
}
