@testable import FindMeCore
import XCTest

final class SharingSessionTests: XCTestCase {
    func testExplicitStartAndLateResponseAfterRestart() throws {
        var intent = SharingIntent()
        XCTAssertNil(intent.generation)
        intent.start()
        let first = try XCTUnwrap(intent.generation)
        XCTAssertTrue(intent.accepts(first))
        intent.stop()
        XCTAssertFalse(intent.accepts(first))
        intent.start()
        XCTAssertFalse(intent.accepts(first))
    }

    func testRoomIsolationRevocationAndDelayedWrite() async throws {
        let rooms = InMemoryRoomStore()
        let room = try await rooms.createOrJoinRoom(passphrase: "fixture-one", displayName: "A")
        let other = try await rooms.createOrJoinRoom(passphrase: "fixture-two", displayName: "C")
        let store = LocalSharingStore()
        let sender = await store.begin(in: room)
        let peer = await store.begin(in: room)
        let outsider = await store.begin(in: other)
        let point = SharedLocation(displayName: "A", latitude: 0, longitude: 1)
        try await store.publish(point, session: sender)
        let visible = try await store.snapshot(session: peer)
        let isolated = try await store.snapshot(session: outsider)
        XCTAssertEqual(visible, [point])
        XCTAssertTrue(isolated.isEmpty)
        await store.end(session: sender)
        let restarted = await store.begin(in: room)
        do {
            try await store.publish(point, session: sender)
            XCTFail("Stale session published")
        } catch SharingError.inactiveSession {}
        do {
            _ = try await store.snapshot(session: sender)
            XCTFail("Stale session read")
        } catch SharingError.inactiveSession {}
        let after = try await store.snapshot(session: restarted)
        XCTAssertTrue(after.isEmpty)
    }
}
