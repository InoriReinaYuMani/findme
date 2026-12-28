import CoreImage.CIFilterBuiltins
import FindMeCore
import SwiftUI

struct GuestEntry: View {
    @EnvironmentObject private var model: RoomViewModel

    @State private var restricted = true

    var body: some View {
        Form {
            if let request = model.lobby, request.state == "waiting" {
                Section("主催者の承認を待っています") {
                    Text("確認番号  " + String((request.id ?? "").prefix(8)))
                        .font(.title3.monospaced())
                    Text("主催者にこの番号を伝えてください。承認後も、共有を開始するまで位置情報は送信されません。")
                    Button("申請を取り消す", role: .destructive) {
                        model.command("leave", target: request.id)
                    }
                }
            } else {
                Section("検証環境") {
                    SecureField("検証用キー", text: $model.stagingKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("検証専用です。実際の移動や安全確認には使用しないでください。")
                        .font(.footnote)
                }
                Section("あなたの名前") {
                    TextField("表示名", text: $model.displayName)
                }
                FriendSection()
                Section("招待された方") {
                    if model.invite != nil {
                        Label("招待を受け取りました", systemImage: "envelope.open")
                        Button("別の招待を使う") { model.invite = nil }
                    } else {
                        TextField("6桁の番号または招待URL", text: $model.passphrase)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Label("QRコードはiPhoneのカメラで読み取れます。", systemImage: "qrcode")
                            .font(.footnote)
                    }
                    Button("ルームに参加") { model.command("join") }
                        .buttonStyle(.borderedProminent)
                    Text("番号での参加には主催者の承認が必要です。入室だけでは位置情報を送信しません。")
                        .font(.footnote)
                }
                if model.invite == nil {
                    Section("主催する方") {
                        Toggle("友達の友達までに限定", isOn: $restricted)
                        Text("オンにすると、招待を持つあなたの友達と、その友達だけが参加できます。")
                            .font(.footnote)
                        Button("新しいルームを作成") {
                            model.command(restricted ? "createCircle" : "create")
                        }
                    }
                }
            }
        }
        .disabled(model.busy)
        .navigationTitle("FindMe")
    }
}

struct GuestManagement: View {
    @EnvironmentObject private var model: RoomViewModel
    @State private var confirmClose = false

    var body: some View {
        List {
            if let state = model.lobby, state.host == true {
                if state.closed == true {
                    Text("受付終了")
                } else {
                    Section("参加方法") {
                        Toggle("全員の承認を必須にする", isOn: Binding(
                            get: { state.review == true },
                            set: { model.command("review", review: $0) }
                        ))
                        Text("番号は常に承認制です。QRやURLは転送されることがあります。心配な場合は招待前にオンにしてください。")
                            .font(.footnote)
                    }
                    tickets(state.tickets ?? [])
                }
                Section("参加者・承認待ち") {
                    Text("本人に確認番号を聞いて照合してください。名前だけでは本人を確認できません。")
                        .font(.footnote)
                    ForEach(state.people ?? []) { person in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(person.name)
                                Text(String(person.id.prefix(8))).font(.caption.monospaced())
                            }
                            Spacer()
                            if person.pending {
                                Button("承認") { model.command("approve", target: person.id) }
                            }
                            if person.id != state.id {
                                Button(person.pending ? "拒否" : "退出させる", role: .destructive) {
                                    model.command("remove", target: person.id)
                                }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
                if state.closed != true {
                    Button("参加受付を終了", role: .destructive) { confirmClose = true }
                }
            }
        }
        .disabled(model.busy)
        .navigationTitle("招待・参加者")
        .confirmationDialog("申請と招待がすべて無効になります", isPresented: $confirmClose, titleVisibility: .visible) {
            Button("受付を終了する", role: .destructive) { model.command("close") }
        }
    }

    @ViewBuilder
    private func tickets(_ list: [LobbyState.Ticket]) -> some View {
        Section("合言葉・15分") {
            if let code = list.first(where: { $0.kind == "code" }) {
                Text(code.value).font(.largeTitle.monospacedDigit().bold())
                expiry(code)
                Button("15分延長") { model.command("extend", target: code.value) }
            }
            Button("新しい番号を発行") { model.command("code") }
        }
        Section("QRコード・15分") {
            if let ticket = list.first(where: { $0.kind == "qr" }), let url = ticket.url {
                if let image = qrImage(url) {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(24)
                        .background(.white)
                        .accessibilityLabel("ルームの招待QRコード")
                }
                expiry(ticket)
            }
            Button("QRコードを再発行") { model.command("qr") }
        }
        Section("個別招待・24時間・1回限り") {
            Button("1人分のURLを発行") { model.command("link") }
            ForEach(list.filter { $0.kind == "link" }.reversed()) { ticket in
                VStack(alignment: .leading, spacing: 10) {
                    expiry(ticket)
                    HStack {
                        if let url = ticket.url {
                            ShareLink(item: url) { Label("共有", systemImage: "square.and.arrow.up") }
                            Button("コピー") { UIPasteboard.general.string = url.absoluteString }
                        }
                        Spacer()
                        Button("取消", role: .destructive) { model.command("revoke", target: ticket.value) }
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private func expiry(_ ticket: LobbyState.Ticket) -> some View {
        Text(ticket.expiry.formatted(date: .abbreviated, time: .shortened) + " まで")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func qrImage(_ url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}
