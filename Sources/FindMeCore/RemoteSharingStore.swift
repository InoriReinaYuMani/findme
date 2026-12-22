import Foundation

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

@available(macOS 12, *)
public actor RemoteSharingStore: SharingStore {
    private struct Point: Decodable {
        let id: UUID
        let displayName: String
        let latitude: Double
        let longitude: Double
    }

    private struct Ticket: Decodable {
        let session: UUID
    }

    private var stagingKey: String?

    public func setStagingKey(_ key: String) throws {
        if key.isEmpty {
            stagingKey = nil
            return
        }
        guard key.range(of: "^[A-Za-z0-9+/=_-]{32,128}$", options: .regularExpression) != nil else {
            throw URLError(.userAuthenticationRequired)
        }
        stagingKey = key
    }

    private let endpoint: URL
    private let credential: @Sendable () async throws -> String
    private let client: URLSession

    public init(endpoint: URL, credential: @escaping @Sendable () async throws -> String) throws {
        guard endpoint.scheme == "https" || (endpoint.scheme == "http" && endpoint.host == "127.0.0.1"),
              endpoint.host != nil, endpoint.user == nil, endpoint.password == nil,
              endpoint.query == nil, endpoint.fragment == nil else { throw URLError(.badURL) }
        self.endpoint = endpoint
        self.credential = credential
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForResource = 8
        client = URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }

    private func post(_ path: String, _ fields: [String: Any]) async throws -> Data {
        var request = URLRequest(url: endpoint.appendingPathComponent(path))
        request.httpMethod = "POST"
        if let stagingKey {
            request.setValue(stagingKey, forHTTPHeaderField: "X-FindMe-Stage")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: fields)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let token = try await credential()
        try Task.checkCancellation()
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (data, response) = try await client.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 401 || http.statusCode == 403 { throw SharingError.inactiveSession }
        guard http.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    public func lobby(_ action: String, target: String? = nil, name: String? = nil,
                      value: String? = nil, review: Bool? = nil) async throws -> LobbyState {
        var fields: [String: Any] = ["action": action]
        fields["target"] = target
        fields["name"] = name
        fields["value"] = value
        if let review { fields["value"] = review }
        let data = try await post("lobby", fields)
        return try JSONDecoder().decode(LobbyState.self, from: data)
    }

    public func begin(in room: Room) async throws -> UUID {
        let data = try await post("begin", ["room": room.id])
        return try JSONDecoder().decode(Ticket.self, from: data).session
    }

    public func publish(_ location: SharedLocation, session: UUID) async throws {
        _ = try await post("publish", [
            "session": session.uuidString.lowercased(),
            "latitude": location.latitude, "longitude": location.longitude
        ])
    }

    public func snapshot(session: UUID) async throws -> [SharedLocation] {
        let data = try await post("snapshot", ["session": session.uuidString.lowercased()])
        return try JSONDecoder().decode([Point].self, from: data).map { point in
            SharedLocation(id: point.id, displayName: point.displayName, latitude: point.latitude, longitude: point.longitude)
        }
    }

    public func end(session: UUID) async throws {
        _ = try await post("end", ["session": session.uuidString.lowercased()])
    }
}
