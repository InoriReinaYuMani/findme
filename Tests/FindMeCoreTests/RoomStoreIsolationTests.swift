@testable import FindMeCore
import XCTest

final class RoomStoreIsolationTests: XCTestCase {
    func testDifferentRoomsKeepTheirLocationsSeparate() async throws {
        let store = InMemoryRoomStore()
        let first = try await store.createOrJoinRoom(passphrase: "fixture-alpha", displayName: "A")
        let second = try await store.createOrJoinRoom(passphrase: "fixture-beta", displayName: "B")
        let firstLocation = SharedLocation(displayName: "A", latitude: 0, longitude: 0)
        let secondLocation = SharedLocation(displayName: "B", latitude: 1, longitude: 1)

        await store.updateLocation(firstLocation, in: first)
        await store.updateLocation(secondLocation, in: second)

        let firstLocations = await store.locations(in: first)
        let secondLocations = await store.locations(in: second)
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(firstLocations, [firstLocation])
        XCTAssertEqual(secondLocations, [secondLocation])
    }

    func testIndependentLocalStoresDoNotShareLocations() async throws {
        let firstStore = InMemoryRoomStore()
        let secondStore = InMemoryRoomStore()
        let first = try await firstStore.createOrJoinRoom(passphrase: "fixture-room", displayName: "A")
        let second = try await secondStore.createOrJoinRoom(passphrase: "fixture-room", displayName: "B")
        let location = SharedLocation(displayName: "A", latitude: 0, longitude: 0)

        await firstStore.updateLocation(location, in: first)

        let firstLocations = await firstStore.locations(in: first)
        let secondLocations = await secondStore.locations(in: second)
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(firstLocations, [location])
        XCTAssertTrue(secondLocations.isEmpty)
    }
}
