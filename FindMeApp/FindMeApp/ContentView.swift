import MapKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var viewModel: RoomViewModel

    var body: some View {
        NavigationStack {
            Group {
                if let room = viewModel.activeRoom {
                    RoomMapView(roomID: room.id)
                } else {
                    JoinRoomView()
                }
            }
            .navigationTitle("FindMe")
        }
    }
}

private struct JoinRoomView: View {
    @EnvironmentObject private var viewModel: RoomViewModel

    var body: some View {
        Form {
            Section("ルーム") {
                TextField("合言葉", text: $viewModel.passphrase)
                    .textInputAutocapitalization(.never)
                TextField("表示名", text: $viewModel.displayName)
                Button("合言葉でルームを作成 / 参加") {
                    viewModel.createOrJoinRoom()
                }
                .buttonStyle(.borderedProminent)
            }

            Section("使い方") {
                Text("同じ合言葉を入力した人が同じルームに入り、「位置共有を開始」を押して許可すると現在地を表示します。")
                Text("この版は端末内のデモです。他の端末には送信しません。")
                    .foregroundStyle(.secondary)
            }
        }
        .alert("入力を確認してください", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}

private struct RoomMapView: View {
    @EnvironmentObject private var viewModel: RoomViewModel
    let roomID: String

    var body: some View {
        VStack(spacing: 0) {
            Map {
                ForEach(viewModel.locations) { location in
                    Annotation(location.displayName, coordinate: CLLocationCoordinate2D(
                        latitude: location.latitude,
                        longitude: location.longitude
                    )) {
                        Image(systemName: "person.circle.fill")
                            .font(.title)
                            .foregroundStyle(.blue)
                    }
                }
            }
            .mapControls {
                MapCompass()
            }

            List {
                Section("端末内デモ") {
                    Button(viewModel.requested ? "位置共有を停止" : "位置共有を開始") {
                        if viewModel.requested {
                            viewModel.stopSharing()
                        } else {
                            viewModel.startSharing()
                        }
                    }
                    if let message = viewModel.errorMessage {
                        Text(message).foregroundStyle(.red)
                    }
                    Text(roomID)
                        .font(.footnote.monospaced())
                }

                Section("参加者") {
                    if viewModel.locations.isEmpty {
                        Text(viewModel.isSharingLocation ? "現在地を取得中です…" : (viewModel.requested ? "許可を待っています" : "位置共有はオフです"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.locations) { location in
                            VStack(alignment: .leading) {
                                Text(location.displayName).font(.headline)
                                Text("\(location.latitude), \(location.longitude)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Button("ルームを退出", role: .destructive) {
                    viewModel.leaveRoom()
                }
            }
            .frame(maxHeight: 280)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(RoomViewModel())
}
