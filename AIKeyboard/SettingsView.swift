import SwiftUI

struct SettingsView: View {
    @Bindable private var settings = GeminiSharedSettings.shared
    @State private var didSave = false
    @State private var newReplyPresetDraft = ""

    var body: some View {
        Form {
            Section {
                SecureField("Gemini API Key", text: $settings.apiKey)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                TextField("模型 ID", text: $settings.model)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Menu("套用預設模型") {
                    ForEach(GeminiSharedSettings.presetModels, id: \.self) { id in
                        Button(id) { settings.model = id }
                    }
                }
            } header: {
                Text("Gemini")
            } footer: {
                Text("與智慧鍵盤共用：\(SharedAppGroup.suiteName)（須在 Apple Developer 啟用 App Group）")
            }

            Section {
                TextEditor(text: $settings.customSystemInstruction)
                    .frame(minHeight: 140)
                    .autocorrectionDisabled()
            } header: {
                Text("System 指令")
            } footer: {
                Text("有填寫時，僅使用此段作為模型的 system instruction，並略過下方語氣／長度／稱呼／額外指示的自動組合。留空則使用自動組合。")
            }

            Section {
                Picker("語氣", selection: $settings.tone) {
                    ForEach(AITone.allCases) { t in
                        Text(t.title).tag(t)
                    }
                }
                .onChange(of: settings.tone) { _, _ in
                    settings.persistSelectedTone()
                }
                Picker("回覆長度", selection: $settings.replyLength) {
                    ForEach(AIReplyLength.allCases) { len in
                        Text(len.title).tag(len)
                    }
                }
                Picker("稱呼", selection: $settings.addressStyle) {
                    ForEach(AIAddressStyle.allCases) { a in
                        Text(a.title).tag(a)
                    }
                }
                TextField("額外指示（選填）", text: $settings.extraInstruction, axis: .vertical)
                    .lineLimit(3 ... 6)
                    .autocorrectionDisabled()
            } header: {
                Text("預設風格（System 指令留空時）")
            }

            Section {
                ForEach(settings.replyDirectionPresets) { preset in
                    TextField("選項文字", text: Binding(
                        get: { preset.title },
                        set: { newValue in
                            guard let i = settings.replyDirectionPresets.firstIndex(where: { $0.id == preset.id }) else { return }
                            settings.replyDirectionPresets[i].title = newValue
                        }
                    ))
                    .autocorrectionDisabled()
                }
                .onDelete(perform: deleteReplyPresets)
                .onMove(perform: moveReplyPresets)
                HStack {
                    TextField("新增選項…", text: $newReplyPresetDraft)
                        .autocorrectionDisabled()
                    Button("加入") { addReplyPreset() }
                }
            } header: {
                Text("期望回覆預設選項")
            } footer: {
                Text("智慧鍵盤橫向選項使用此列表。點「編輯」可刪除與拖曳排序。變更後請按「儲存」。")
            }

            Section {
                Button("儲存") {
                    settings.save()
                    didSave = true
                }
                if didSave {
                    Text("已儲存")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Text("設定 → 一般 → 鍵盤 → 鍵盤 → 加入「智慧鍵盤」，並開啟「允許完整取用」以便連線 Gemini。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } header: {
                Text("鍵盤")
            }
        }
        .navigationTitle("設定")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .onAppear {
            settings.reload()
            didSave = false
        }
    }

    private func addReplyPreset() {
        let t = newReplyPresetDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        settings.replyDirectionPresets.append(ReplyDirectionPreset(title: t))
        newReplyPresetDraft = ""
    }

    private func deleteReplyPresets(at offsets: IndexSet) {
        settings.replyDirectionPresets.remove(atOffsets: offsets)
    }

    private func moveReplyPresets(from source: IndexSet, to destination: Int) {
        settings.replyDirectionPresets.move(fromOffsets: source, toOffset: destination)
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
