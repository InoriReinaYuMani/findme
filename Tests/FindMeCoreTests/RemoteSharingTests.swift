@testable import FindMeCore
import XCTest

#if os(macOS)
@available(macOS 12, *)
final class RemoteSharingTests: XCTestCase {
    func testTwoClientsThroughLoopback() async throws {
        let rooms = InMemoryRoomStore()
        let room = try await rooms.createOrJoinRoom(passphrase: "fixture-http", displayName: "alpha")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        process.arguments = ["node", root.appendingPathComponent("relay/fixture.mjs").path]
        process.environment = ["PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin", "FIXTURE_ROOM": room.id]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        let raw = try XCTUnwrap(String(data: output.fileHandleForReading.availableData, encoding: .utf8))
        let port = try XCTUnwrap(Int(raw))
        let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)"))
        let first = try RemoteSharingStore(endpoint: url) { "alpha" }
        let second = try RemoteSharingStore(endpoint: url) { "beta" }
        let sender = try await first.begin(in: room)
        let peer = try await second.begin(in: room)
        try await first.publish(SharedLocation(displayName: "spoof", latitude: 0, longitude: 1), session: sender)
        let visible = try await second.snapshot(session: peer)
        XCTAssertEqual(visible.map(\.displayName), ["alpha"])
        XCTAssertEqual(visible.first?.longitude, 1)
        try await first.end(session: sender)
        let after = try await second.snapshot(session: peer)
        XCTAssertTrue(after.isEmpty)
        try await second.end(session: peer)
    }
}
#endif
