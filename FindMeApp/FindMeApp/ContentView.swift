import MapKit
import SwiftUI

private let ocean = Color(red: 0.02, green: 0.38, blue: 0.42)

struct ContentView: View {
    @EnvironmentObject private var viewModel: RoomViewModel

    var body: some View {
        NavigationStack {
            if let room = viewModel.activeRoom {
                RoomMapView(roomID: room.id)
            } else if viewModel.remoteMode {
                GuestEntry()
            } else {
                JoinRoomView()
            }
        }
        .onOpenURL { viewModel.openInvite($0) }
        .task(id: viewModel.lobby?.id) {
            if viewModel.lobby != nil { await viewModel.refreshLobby() }
        }
        .alert("FindMe", isPresented: Binding(
            get: { viewModel.notice != nil },
            set: { if !$0 { viewModel.notice = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.notice ?? "")
        }
    }
}

private struct JoinRoomView: View {
    @EnvironmentObject private var viewModel: RoomViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 12) {
                    Image(systemName: "location.north.fill")
                        .rotationEffect(.degrees(32))
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 50)
                        .background(ocean.gradient, in: RoundedRectangle(cornerRadius: 16))
                    Text("FindMe")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 18) {
                    Text("ルームに入る")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    field("合言葉", icon: "key.fill", value: $viewModel.passphrase)
                        .textInputAutocapitalization(.never)
                    field("表示名", icon: "person.fill", value: $viewModel.displayName)
                    Button {
                        viewModel.createOrJoinRoom()
                    } label: {
                        Label("ルームを作成 / 参加", systemImage: "arrow.right.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 38)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ocean)
                    .accessibilityLabel("合言葉でルームを作成 / 参加")
                }
                .padding(20)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))

                VStack(alignment: .leading, spacing: 6) {
                    Label("この端末だけのデモ", systemImage: "iphone")
                        .font(.subheadline.bold())
                    Text("入室後に「位置共有を開始」を押して許可すると、地図に現在地が表示されます。他の端末には送信されません。")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                        .lineSpacing(3)
                }
                .padding(.horizontal, 6)
            }
            .frame(maxWidth: 480)
            .padding(20)
            .padding(.top, 16)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            LinearGradient(colors: [ocean.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center)
                .background(Color(.systemGroupedBackground))
                .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert("入力を確認してください", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private func field(_ title: String, icon: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .accessibilityHidden(true)
            TextField(title + "を入力", text: value)
                .accessibilityLabel(Text(title))
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(Color(.systemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private struct RoomMapView: View {
    @EnvironmentObject private var viewModel: RoomViewModel
    let roomID: String
    @State private var confirmingExit = false

    var body: some View {
        GeometryReader { size in
            VStack(spacing: 0) {
                roomMap
                    .frame(height: size.size.height * 0.5)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        sharingControls
                        if viewModel.remoteMode {
                            NavigationLink("班分け・点呼") { TeamView() }
                        }
                        if viewModel.lobby?.host == true {
                            NavigationLink("招待・参加者の管理") { GuestManagement() }
                        }
                        Divider()
                        participants
                        Text("ルームID  \(roomID)")
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: 520, alignment: .leading)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .confirmationDialog("ルームを退出しますか？", isPresented: $confirmingExit) {
            Button(viewModel.lobby?.host == true ? "全員のルームを終了" : "退出", role: .destructive) {
                viewModel.command("leave", target: viewModel.lobby?.id)
            }
        }
        .navigationTitle("FindMe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("退出", role: .destructive) {
                    if viewModel.remoteMode {
                        confirmingExit = true
                    } else {
                        viewModel.leaveRoom()
                    }
                }
                .accessibilityLabel("ルームを退出")
            }
        }
    }

    private var roomMap: some View {
        Map {
            ForEach(viewModel.locations) { location in
                let team = viewModel.lobby?.team(for: location.id)
                let label = team.map { "第\($0)班 " } ?? ""
                Annotation(label + location.displayName, coordinate: CLLocationCoordinate2D(
                    latitude: location.latitude,
                    longitude: location.longitude
                )) {
                    Image(systemName: "person.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(team.map(teamColor) ?? ocean, in: Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 3))
                        .shadow(radius: 3, y: 2)
                }
            }
        }
        .mapControls { MapCompass() }
        .overlay(alignment: .topLeading) {
            Label(viewModel.remoteMode ? "招待ルーム" : "端末内デモ", systemImage: "iphone")
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .padding(12)
                .allowsHitTesting(false)
        }
    }

    private var status: String {
        if !viewModel.requested { return "位置共有はオフです" }
        if !viewModel.isSharingLocation { return "許可を待っています" }
        if viewModel.locations.isEmpty { return "現在地を取得中です…" }
        return viewModel.remoteMode ? "位置共有中" : "位置共有中（この端末のみ）"
    }

    private var sharingControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(status, systemImage: viewModel.requested ? "location.fill" : "location.slash")
                .font(.headline)
            Button {
                if viewModel.requested {
                    viewModel.stopSharing()
                } else {
                    viewModel.startSharing()
                }
            } label: {
                Label(viewModel.requested ? "位置共有を停止" : "位置共有を開始",
                      systemImage: viewModel.requested ? "stop.fill" : "location.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 38)
            }
            .buttonStyle(.borderedProminent)
            .tint(viewModel.requested ? Color(red: 0.73, green: 0.17, blue: 0.2) : ocean)
            if viewModel.remoteMode {
                Text("開始するとルーム内の全員に現在地を共有します。最長6時間で停止します。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let message = viewModel.errorMessage {
                Text(message).foregroundStyle(.red)
            }
        }
    }

    private var participants: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("参加者")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if viewModel.locations.isEmpty {
                Text("表示できる位置情報はありません")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(viewModel.locations) { location in
                HStack(spacing: 12) {
                    Image(systemName: "person.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(location.displayName).font(.headline)
                        Text("\(location.latitude), \(location.longitude)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(RoomViewModel())
}
