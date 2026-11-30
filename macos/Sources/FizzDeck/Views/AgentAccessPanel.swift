import FizzDeckContext
import SwiftUI
import UniformTypeIdentifiers

struct AgentAccessPanel: View {
    @Environment(RepositoryStore.self) private var store
    let project: String

    private var sharing: AgentContextSharing { store.agentContext }

    var body: some View {
        let root = sharing.sharedRoot(for: project)
        let grant = sharing.grant(for: project)
        Panel(title: FizzL10n.text("Agent 访问", "Agent access"), symbol: "link") {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(FizzL10n.text("允许 Agent 读取此项目", "Allow agents to read this project"), isOn: Binding(
                        get: { sharing.sharedRoot(for: project) != nil },
                        set: { enabled in perform { try sharing.set(enabled, project: project, store: store) } }
                    ))
                    .toggleStyle(.switch)
                    .font(FizzTypography.body)
                    caption("已连接的 Agent 可列出此项目，读取脱敏的会话摘要和项目状态。",
                            "Connected agents can list this project and read redacted session summaries and project status.")
                }
                if let root, let grant {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(FizzL10n.text("共享会话原文", "Share original messages"), isOn: Binding(
                            get: { sharing.grant(for: project)?.transcriptScope != nil },
                            set: { enabled in perform { try sharing.setTranscripts(enabled, project: project, store: store) } }
                        ))
                        .toggleStyle(.switch)
                        .font(FizzTypography.body)
                        caption("共享 Codex 和 Claude Code 的用户与助手消息。原文可能含私人内容。",
                                "Shares user and assistant messages from Codex and Claude Code. They may contain private information.")
                    }
                    HStack {
                        Text(FizzL10n.text("项目记忆", "Project memory")).font(FizzTypography.body(.medium))
                        Spacer()
                        FizzActionButton(title: FizzL10n.text("添加文档…", "Add document…"), symbol: "plus", height: .compact) {
                            chooseDocument(in: root)
                        }
                    }
                    caption("只共享选中文档的副本。重新添加可更新内容。", "Shares copies of selected documents. Add a document again to update its copy.")
                    ForEach(grant.memories ?? []) { memory in
                        HStack {
                            Text(memory.path).font(FizzTypography.caption).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Button(FizzL10n.text("移除", "Remove")) {
                                perform { try sharing.removeMemory(memory.id, project: project) }
                            }
                            .controlSize(.small)
                            .accessibilityLabel(FizzL10n.text("移除 \(memory.path)", "Remove \(memory.path)"))
                        }
                    }
                }
            }
        } accessory: {
            if let root, let helper = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("fizzdeck-mcp").path,
               FileManager.default.isExecutableFile(atPath: helper) {
                Menu(FizzL10n.text("复制连接配置", "Copy connection setup")) {
                    Button(FizzL10n.text("Codex 命令", "Codex command")) {
                        let quoted = "'" + helper.replacingOccurrences(of: "'", with: "'\\''") + "'"
                        SystemActions.copy("codex mcp add fizzdeck -- \(quoted)", feedback: nil)
                    }
                    Button(FizzL10n.text("Claude Desktop 配置", "Claude Desktop config")) {
                        let config = ["mcpServers": ["fizzdeck": ["command": helper]]]
                        if let bytes = try? JSONSerialization.data(withJSONObject: config, options: [.prettyPrinted, .withoutEscapingSlashes]) {
                            SystemActions.copy(String(decoding: bytes, as: UTF8.self), feedback: nil)
                        }
                    }
                    Button(FizzL10n.text("项目根路径", "Project root path")) { SystemActions.copy(root, feedback: nil) }
                }
                .controlSize(.small)
            }
        }
    }

    private func caption(_ chinese: String, _ english: String) -> some View {
        Text(FizzL10n.text(chinese, english))
            .font(FizzTypography.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func chooseDocument(in root: String) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: root, isDirectory: true)
        panel.allowedContentTypes = ["md", "markdown", "txt"].compactMap { UTType(filenameExtension: $0) }
        panel.prompt = FizzL10n.text("添加文档", "Add document")
        panel.resolvesAliases = false
        guard panel.runModal() == .OK, let file = panel.url else { return }
        perform { try sharing.addMemory(at: file, project: project) }
    }

    private func perform(_ action: () throws -> Void) {
        let message: String
        do { try action(); return }
        catch ProjectContextDisk.ReadError.memoryLimit {
            message = FizzL10n.text("每个项目最多可共享 8 份文档", "You can share up to 8 documents per project")
        } catch CocoaError.fileReadTooLarge {
            message = FizzL10n.text("文档不能超过 64 KB", "Choose a document of 64 KB or less")
        } catch CocoaError.fileReadNoPermission, CocoaError.fileReadInapplicableStringEncoding {
            message = FizzL10n.text("请选择项目内的 UTF-8 文本文件", "Choose a UTF-8 text file inside the project")
        } catch {
            message = FizzL10n.text("未能更改 Agent 访问", "Couldn’t change Agent access")
        }
        ToastCenter.shared.show(message, symbol: "exclamationmark.triangle", tint: FizzTheme.statusWarning)
    }
}
