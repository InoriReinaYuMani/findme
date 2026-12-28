import FindMeCore
import SwiftUI

func teamColor(_ number: Int) -> Color {
    Color(hue: (Double(number) * 0.618034).truncatingRemainder(dividingBy: 1), saturation: 0.83, brightness: 0.73)
}

struct FriendSection: View {
    @EnvironmentObject private var model: RoomViewModel
    @State private var alias = ""
    @State private var code = ""

    var body: some View {
        Section("友達の相互登録") {
            if let own = model.profile?.friendCode {
                Text("自分のコード").font(.caption)
                Text(own).monospaced().textSelection(.enabled)
                ShareLink(item: own) { Label("コードを渡す", systemImage: "square.and.arrow.up") }
                TextField("自分用の呼び名", text: $alias)
                TextField("相手のコード", text: $code)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("友達を登録") {
                    model.command("friend", alias: alias, code: code.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                .disabled(alias.isEmpty || code.isEmpty)
                ForEach(model.profile?.friends ?? []) { friend in
                    LabeledContent(friend.name, value: friend.confirmed ? "登録済み" : "相互登録待ち")
                }
                Button("登録状況を更新") { model.command("status") }
            } else {
                Button("自分の友達コードを発行") { model.command("register") }
            }
            Text("お互いにコードを入力し、登録状況を更新してください。コードは本人同士で交換し、アプリを終了せずにお試しください。登録は最長48時間です。")
                .font(.footnote)
        }
    }
}

struct TeamView: View {
    @EnvironmentObject private var model: RoomViewModel
    @State private var ending = false

    var body: some View {
        Form {
            if let state = model.lobby, state.state == "inside" {
                Section(state.restricted == true ? "主催者の友達の友達まで" : "通常の招待ルーム") {
                    if let number = state.teamNumber {
                        Label("第\(number)班" + (state.leader == true ? "・班長" : ""), systemImage: "person.3.fill")
                            .foregroundStyle(teamColor(number))
                    } else {
                        Text("班長が友達を事前に登録できます。班員は登録されると自動で班に入ります。")
                        Button("班長として班を作る") { model.command("teamStart") }
                    }
                }
                if let roster = state.roster, state.leader == true {
                    rollCall(roster)
                    Section("班員を追加（班長を含めて5人まで）") {
                        ForEach((state.friends ?? []).filter { $0.confirmed }) { friend in
                            Button("+ " + friend.name + " ・" + String(friend.id.suffix(4))) {
                                model.command("teamAdd", target: friend.id)
                            }
                            .disabled(roster.count >= 5)
                        }
                        Text("相互登録した友達を選択してください。他の班との重複はできません。")
                            .font(.footnote)
                    }
                    Button("班を解散", role: .destructive) { ending = true }
                }
                FriendSection()
            }
        }
        .disabled(model.busy)
        .navigationTitle("班分け・点呼")
        .confirmationDialog("名簿と点呼結果を削除しますか？", isPresented: $ending) {
            Button("班を解散", role: .destructive) { model.command("teamEnd") }
        }
    }

    private func rollCall(_ roster: [LobbyState.Member]) -> some View {
        let count = roster.filter { $0.checked }.count
        return Section("合流確認 \(count)/\(roster.count)人") {
            if count == roster.count { Label("全員合流済み", systemImage: "checkmark.circle.fill") }
            Text("実際に会えた人をタップしてください。退出するとチェックは外れます。班長が退出すると班は解散します。")
                .font(.footnote)
            ForEach(roster) { member in
                Button {
                    model.command("teamCheck", target: member.id)
                } label: {
                    HStack {
                        Image(systemName: member.checked ? "checkmark.circle.fill" : "circle")
                        Text(member.name)
                        Spacer()
                        Text(member.inside ? "入室済み" : "未入室").font(.caption)
                    }
                }
                .disabled(!member.inside)
                .swipeActions {
                    if member.id != roster.first?.id {
                        Button("班から外す", role: .destructive) { model.command("teamDrop", target: member.id) }
                    }
                }
            }
        }
    }
}
