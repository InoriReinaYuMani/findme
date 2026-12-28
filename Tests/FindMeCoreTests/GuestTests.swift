@testable import FindMeCore
import XCTest

final class GuestTests: XCTestCase {
    func testTeamPinUsesParticipantIdentity() throws {
        let participant = UUID()
        let data = Data("""
        {"state":"inside","teamNumber":2,"leader":true,"pins":{"\(participant.uuidString.lowercased())":2},
         "roster":[{"id":"member","name":"Guest","inside":true,"checked":false}]}
        """.utf8)
        let state = try JSONDecoder().decode(LobbyState.self, from: data)
        XCTAssertEqual(state.team(for: participant), 2)
        XCTAssertNil(state.team(for: UUID()))
        XCTAssertEqual(state.roster?.first?.checked, false)
        XCTAssertEqual(state.roster?.first?.inside, true)
    }

    func testInviteFormat() {
        let token = String(repeating: "a", count: 48)
        let link = "findme-guest://join/" + token
        XCTAssertEqual(LobbyState.invitation(link), token)
        XCTAssertNil(LobbyState.invitation(link + "?redirect=example"))
        XCTAssertNil(LobbyState.invitation("findme-guest://join/000000"))
        XCTAssertNil(LobbyState.invitation("other://join/" + token))
    }

    #if os(macOS)
    @available(macOS 12, *)
    func testApprovedGuestThroughHTTP() async throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        process.arguments = ["node", root.appendingPathComponent("relay/guest.mjs").path]
        process.environment = ["PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin"]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let raw = try XCTUnwrap(String(data: output.fileHandleForReading.availableData, encoding: .utf8))
        let port = try XCTUnwrap(Int(raw))
        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)"))
        let host = try RemoteSharingStore(endpoint: url) { String(repeating: "a", count: 64) }
        let guest = try RemoteSharingStore(endpoint: url) { String(repeating: "b", count: 64) }
        let created = try await host.lobby("create", name: "Host")
        let code = try XCTUnwrap(created.tickets?.first { $0.kind == "code" })
        let request = try await guest.lobby("join", name: "Guest", value: code.value)
        XCTAssertNil(request.room)
        XCTAssertEqual(request.state, "waiting")
        _ = try await host.lobby("approve", target: request.id)
        let granted = try await guest.lobby("status")
        XCTAssertEqual(created.room, granted.room)
        XCTAssertNil(granted.tickets)
        let room = Room(id: try XCTUnwrap(granted.room), passphrase: "")
        let session = try await guest.begin(in: room)
        _ = try await host.lobby("remove", target: request.id)
        do {
            _ = try await guest.snapshot(session: session)
            XCTFail("Removed guest retained access")
        } catch SharingError.inactiveSession {}
    }
    #endif
}
