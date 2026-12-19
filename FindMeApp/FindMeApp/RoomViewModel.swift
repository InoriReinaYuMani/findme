import CoreLocation
import FindMeCore
import Foundation
import MapKit

@MainActor
final class RoomViewModel: NSObject, ObservableObject {
    @Published var passphrase = ""
    @Published var displayName = ""
    @Published var activeRoom: Room?
    @Published var locations: [SharedLocation] = []
    @Published var errorMessage: String?
    @Published var isSharingLocation = false

    private let store: RoomStore
    private let sharing: any SharingStore
    private var locationManager: CLLocationManager?
    private var intent = SharingIntent()
    private var worker: Task<Void, Never>?
    private var latest: CLLocation?
    private var started = Date()
    private var joining = false
    @Published private(set) var requested = false
    private let participantID = UUID()

    init(sharing: any SharingStore = LocalSharingStore()) {
        self.sharing = sharing
        self.store = InMemoryRoomStore()
        super.init()
    }

    func createOrJoinRoom() {
        guard !joining, activeRoom == nil else { return }
        joining = true
        Task {
            defer { joining = false }
            do {
                let room = try await store.createOrJoinRoom(passphrase: passphrase, displayName: displayName)
                activeRoom = room
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func leaveRoom() {
        stopSharing()
        activeRoom = nil
        errorMessage = nil
    }

    func startSharing() {
        guard activeRoom != nil, !requested else { return }
        errorMessage = nil
        intent.start()
        requested = true
        let manager = CLLocationManager()
        locationManager = manager
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            locationManagerDidChangeAuthorization(manager)
        }
    }

    func stopSharing() {
        intent.stop()
        worker?.cancel()
        worker = nil
        locationManager?.delegate = nil
        locationManager?.stopUpdatingLocation()
        locationManager = nil
        latest = nil
        locations = []
        requested = false
        isSharingLocation = false
    }

    private func run(room: Room, generation: UUID) async {
        var token: UUID?
        do {
            let session = try await sharing.begin(in: room)
            token = session
            while intent.accepts(generation), !Task.isCancelled {
                if let point = latest {
                    latest = nil
                    let name = (try? RoomValidator.normalizedDisplayName(displayName)) ?? "自分"
                    let value = SharedLocation(
                        id: participantID, displayName: name,
                        latitude: point.coordinate.latitude, longitude: point.coordinate.longitude
                    )
                    try await sharing.publish(value, session: session)
                }
                guard intent.accepts(generation) else { break }
                let snapshot = try await sharing.snapshot(session: session)
                guard intent.accepts(generation) else { break }
                locations = snapshot
                try await Task.sleep(nanoseconds: 2_000_000_000)
            }
        } catch {
            if intent.accepts(generation) {
                stopSharing()
                errorMessage = "位置共有を中断しました。再度開始してください。"
            }
        }
        if let token {
            let backend = sharing
            Task {
                do {
                    try await backend.end(session: token)
                } catch {
                    errorMessage = "前の共有セッションの停止を確認できませんでした。"
                }
            }
        }
    }
}

extension RoomViewModel: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager === locationManager, let room = activeRoom, let generation = intent.generation else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            guard worker == nil else { return }
            started = Date()
            manager.startUpdatingLocation()
            isSharingLocation = true
            worker = Task { await run(room: room, generation: generation) }
        case .notDetermined where worker == nil:
            return
        default:
            stopSharing()
            errorMessage = "位置情報を利用できません。設定で許可を確認してください。"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard manager === locationManager, isSharingLocation, let point = locations.last,
              point.timestamp >= started, point.horizontalAccuracy >= 0 else { return }
        latest = point
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard manager === locationManager, (error as? CLError)?.code != .locationUnknown else { return }
        stopSharing()
        errorMessage = "現在地を取得できませんでした。"
    }
}
