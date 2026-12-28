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

    let remote: RemoteSharingStore?
    @Published var stagingKey = ""
    @Published var lobby: LobbyState?
    @Published var profile: LobbyState?
    @Published var invite: String?
    @Published var busy = false
    @Published var notice: String?
    var remoteMode: Bool { remote != nil }
    private var revision = 0
    private var deadline: Task<Void, Never>?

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
        let address = Bundle.main.object(forInfoDictionaryKey: "GuestRelay") as? String
        if let address, !address.isEmpty, let url = URL(string: address), url.scheme == "https" {
            let token = (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").lowercased()
            remote = try? RemoteSharingStore(endpoint: url) { token }
        } else {
            remote = nil
        }
        if let remote { self.sharing = remote } else { self.sharing = sharing }
        self.store = InMemoryRoomStore()
        super.init()
    }

    func openInvite(_ url: URL) {
        guard remoteMode, lobby == nil, !busy, let token = LobbyState.invitation(url.absoluteString) else {
            notice = "招待を開けません。通信設定と入室状態をご確認ください。"
            return
        }
        invite = token
        passphrase = ""
    }

    func command(_ action: String, target: String? = nil, review: Bool? = nil,
                 alias: String? = nil, code: String? = nil) {
        guard let remote, !busy else { return }
        let joiningRoom = action == "create" || action == "createCircle" || action == "join"
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if joiningRoom && (name.isEmpty || name.utf16.count > 64) {
            notice = "短い表示名を入力してください。"
            return
        }
        let entry = invite ?? LobbyState.invitation(passphrase) ?? passphrase
        if action == "join" && entry.count != 48 && !(entry.count == 6 && entry.allSatisfy({ $0.isNumber })) {
            notice = "6桁の番号または招待URLを入力してください。"
            return
        }
        if action == "leave" { stopSharing() }
        busy = true
        revision += 1
        Task {
            defer { busy = false }
            do {
                if joiningRoom || lobby == nil {
                    try await remote.setStagingKey(stagingKey.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                let result = try await remote.lobby(action, target: target, name: joiningRoom ? name : alias,
                                                    value: action == "join" ? entry : code, review: review)
                apply(result)
                if joiningRoom {
                    invite = nil
                    passphrase = ""
                }
            } catch {
                notice = "操作できませんでした。検証用キー、招待期限、友達の相互登録、班の重複や定員をご確認ください。"
                if let state = try? await remote.lobby("status") { apply(state) }
            }
        }
    }

    func refreshLobby() async {
        guard let remote else { return }
        while !Task.isCancelled {
            if !busy {
                let current = revision
                do {
                    let result = try await remote.lobby("status")
                    if current == revision && !Task.isCancelled {
                        let ended = lobby != nil && result.state == "outside"
                        apply(result)
                        if ended { notice = "受付が終了したか、ルームから退出しました。" }
                    }
                } catch {
                    if current == revision && requested { stopSharing() }
                }
            }
            try? await Task.sleep(for: .seconds(5))
        }
    }

    private func apply(_ result: LobbyState) {
        profile = result
        lobby = result.state == "outside" ? nil : result
        if let room = result.room {
            if activeRoom?.id != room {
                stopSharing()
                activeRoom = Room(id: room, passphrase: "")
                errorMessage = nil
            }
        } else if activeRoom != nil {
            leaveRoom()
        }
    }

    func createOrJoinRoom() {
        guard !remoteMode, !joining, activeRoom == nil else { return }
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
        if remoteMode {
            deadline = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(21600)) } catch { return }
                self?.stopSharing()
                self?.notice = "6時間が経過しました。続けるにはもう一度共有を開始してください。"
            }
        }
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
        deadline?.cancel()
        deadline = nil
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
