import Observation
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private var hosting: UIHostingController<SmartKeyboardView>?

    override func viewDidLoad() {
        super.viewDidLoad()
        let hosting = UIHostingController(rootView: makeRootView())
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        hosting.view.backgroundColor = .clear
        addChild(hosting)
        view.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        hosting.didMove(toParent: self)
        self.hosting = hosting
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        GeminiSharedSettings.shared.reload()
        hosting?.rootView = makeRootView()
    }

    private func makeRootView() -> SmartKeyboardView {
        SmartKeyboardView(
            insertText: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            deleteBackward: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            settings: GeminiSharedSettings.shared
        )
    }
}

// MARK: - Section chrome

private enum KeyboardSectionStyle {
    case normal
    case error
}

private struct KeyboardSectionCard<Content: View>: View {
    var style: KeyboardSectionStyle = .normal
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(backgroundFill)
            }
    }

    private var backgroundFill: Color {
        switch style {
        case .normal:
            Color(.secondarySystemGroupedBackground)
        case .error:
            Color.red.opacity(0.12)
        }
    }
}

// MARK: - Subviews

private struct SmartKeyboardHeader: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("智慧回覆")
                .font(.headline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SmartKeyboardStatusCard: View {
    @Bindable var settings: GeminiSharedSettings

    var body: some View {
        KeyboardSectionCard {
            VStack(spacing: 6) {
                Text(settings.hasAPIKey ? settings.model : "請在主 App 設定 API Key")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                Text(settings.personalitySummary)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct SmartKeyboardErrorBanner: View {
    let message: String

    var body: some View {
        KeyboardSectionCard(style: .error) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.red)
                    .imageScale(.medium)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct MessageSectionCard: View {
    @Binding var theirMessage: String
    var onPaste: () -> Void

    var body: some View {
        KeyboardSectionCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("對方的訊息")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Button(action: onPaste) {
                        Label("貼上剪貼簿", systemImage: "doc.on.clipboard")
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                TextField("可改用主畫面複製後按貼上", text: $theirMessage, axis: .vertical)
                    .font(.subheadline)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2 ... 4)
                    .autocorrectionDisabled()
            }
        }
    }
}

private struct DirectionSectionCard: View {
    @Bindable var settings: GeminiSharedSettings
    @Binding var replyDirection: String
    var onPresetSelect: () -> Void

    private var presets: [ReplyDirectionPreset] {
        settings.replyDirectionPresets.filter {
            !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        KeyboardSectionCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("期望回覆方向（點選）")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presets) { preset in
                            let label = preset.title.trimmingCharacters(in: .whitespacesAndNewlines)
                            let isSelected = replyDirection == label
                            Group {
                                if isSelected {
                                    Button(label) {
                                        replyDirection = label
                                        onPresetSelect()
                                    }
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                } else {
                                    Button(label) {
                                        replyDirection = label
                                        onPresetSelect()
                                    }
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.vertical, 2)
                }
                TextField("或自填期望…", text: $replyDirection, axis: .vertical)
                    .font(.subheadline)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1 ... 2)
                    .autocorrectionDisabled()
            }
        }
    }
}

private struct ActionBarCard: View {
    var settings: GeminiSharedSettings
    var isGenerating: Bool
    var generate: () -> Void
    var deleteBackward: () -> Void

    var body: some View {
        KeyboardSectionCard {
            HStack(spacing: 10) {
                Button(action: generate) {
                    Group {
                        if isGenerating {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Label("產生回覆", systemImage: "wand.and.stars")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!settings.hasAPIKey || isGenerating)
                Button(action: deleteBackward) {
                    Label("刪一字", systemImage: "delete.left")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityLabel("刪一字")
            }
        }
    }
}

// MARK: - Root

struct SmartKeyboardView: View {
    let insertText: (String) -> Void
    let deleteBackward: () -> Void
    @Bindable var settings: GeminiSharedSettings

    @State private var theirMessage = ""
    @State private var replyDirection = ""
    @State private var isGenerating = false
    @State private var lastError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                SmartKeyboardHeader()
                SmartKeyboardStatusCard(settings: settings)
                if let lastError {
                    SmartKeyboardErrorBanner(message: lastError)
                }
                MessageSectionCard(
                    theirMessage: $theirMessage,
                    onPaste: {
                        if let s = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !s.isEmpty
                        {
                            theirMessage = s
                            lastError = nil
                        } else {
                            lastError = "剪貼簿沒有文字"
                        }
                    }
                )
                DirectionSectionCard(
                    settings: settings,
                    replyDirection: $replyDirection,
                    onPresetSelect: { lastError = nil }
                )
                ActionBarCard(
                    settings: settings,
                    isGenerating: isGenerating,
                    generate: generateReply,
                    deleteBackward: deleteBackward
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        .onAppear {
            settings.reload()
            lastError = nil
        }
    }

    private func generateReply() {
        lastError = nil
        let their = theirMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let direction = replyDirection.trimmingCharacters(in: .whitespacesAndNewlines)
        if their.isEmpty {
            lastError = "請填寫對方的訊息"
            return
        }
        isGenerating = true
        Task {
            do {
                settings.reload()
                let text = try await GeminiClient.generateChatReply(
                    theirMessage: their,
                    replyDirection: direction,
                    settings: settings
                )
                await MainActor.run {
                    insertText(text)
                    theirMessage = ""
                    replyDirection = ""
                    isGenerating = false
                }
            } catch {
                await MainActor.run {
                    lastError = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                    isGenerating = false
                }
            }
        }
    }
}
