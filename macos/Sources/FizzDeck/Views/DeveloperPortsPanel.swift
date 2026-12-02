import SwiftUI

struct DeveloperPortsPanel: View {
    let wide: Bool

    var body: some View {
        DeveloperPortList(wide: wide)
    }
}

struct DeveloperPortList: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    var project: RepoProject? = nil
    var managedChanged: (Bool) -> Void = { _ in }
    var wide = false

    @State private var rows: [DeveloperListener] = []
    @State private var scanError: DoctorListenerFailure?
    @State private var refreshing = true
    @State private var revision = 0
    @State private var pending: DeveloperListener?
    @State private var stopping = false

    private struct Query: Equatable {
        let projects: [PreviewProject]
        let port: Int?
        let activity: [String]
        let revision: Int
    }

    var body: some View {
        let query = Query(
            projects: store.projects.compactMap { PreviewProject.from($0, actions: actions) },
            port: project.flatMap { actions.developmentPort(for: $0) }, activity: actions.busy.keys.sorted(), revision: revision
        )
        Group {
            if let project {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    HStack(spacing: FizzSpacing.row) {
                        scanStatus
                        Spacer(minLength: 4)
                        refreshButton
                        if !rows.contains(where: { $0.owner?.path == project.path }), !refreshing, scanError == nil {
                            FizzActionButton(title: FizzL10n.text("启动", "Start"), height: .compact, prominence: .primary) {
                                Task { await actions.launch(project, store: store); revision += 1 }
                            }
                            .disabled(actions.isBusy(project.path) || actions.hasTrackedDevelopmentLaunch(at: project.path))
                        }
                    }
                    listenerRows
                }
            } else {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    HStack(spacing: 7) {
                        FizzIcon(.md, symbol: "network")
                            .frame(width: 16)
                            .accessibilityHidden(true)
                        Text(FizzL10n.text("开发监听端口", "Development ports"))
                            .font(FizzTypography.sectionTitle)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 12)
                        refreshButton
                    }
                    .frame(minHeight: FizzControlHeight.compact.rawValue)

                    scanStatus
                    if !rows.isEmpty {
                        DeveloperPortTopology(rows: rows, wide: wide, actions: listenerActions)
                            .disabled(stopping || refreshing)
                    }
                }
            }
        }
        .task(id: query) {
            refreshing = true
            let ports = query.port.map { Set([$0]) } ?? PortConflictService.commonPorts.union(query.projects.map(\.port))
            do {
                let result = try await DeveloperListener.scan(ports: ports, projects: query.projects)
                guard !Task.isCancelled else { return }
                rows = result
                scanError = nil
                managedChanged(result.contains { $0.owner?.path == project?.path && $0.owner != nil })
            } catch {
                guard !Task.isCancelled else { return }
                rows = []; scanError = DoctorListenerFailure(error); managedChanged(false)
            }
            refreshing = false
        }
        .alert(item: $pending) { row in
            Alert(
                title: Text(FizzL10n.text("停止 :\(row.conflict.port) 的这个进程？", "Stop this process on port \(row.conflict.port)?")),
                message: Text(FizzL10n.text("\(row.label)\n\(row.process.details)\n确认后仅发送 SIGTERM。", "\(row.label)\n\(row.process.details)\nThis sends SIGTERM only.")),
                primaryButton: .cancel(Text(FizzL10n.text("取消", "Cancel"))),
                secondaryButton: .destructive(Text(FizzL10n.text("确认停止", "Stop process"))) {
                    if let owner = row.owner, !isRegistered(owner) {
                        show(.refused(FizzL10n.text("项目已变化，请刷新后重新确认", "The project has changed. Refresh and confirm again.")))
                        revision += 1
                        return
                    }
                    stopping = true
                    Task {
                        let result = await PortConflictService.terminateConfirmed(
                            row.conflict.confirmedByUser(), only: row.process, managedBy: row.owner
                        )
                        show(result); stopping = false; revision += 1
                    }
                }
            )
        }
    }

    @ViewBuilder
    private var scanStatus: some View {
        if let scanError {
            Text(scanError.message)
                .font(FizzTypography.caption)
                .fizzStatus(FizzTheme.statusWarning)
        } else if refreshing {
            ProgressView()
                .controlSize(.mini)
                .accessibilityLabel(FizzL10n.text("核对监听进程", "Checking listening processes"))
        } else if rows.isEmpty {
            Text(project == nil ? FizzL10n.text("未发现可见的开发端口监听", "No visible processes are listening on development ports.") : FizzL10n.text("未发现监听", "No listeners found"))
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var refreshButton: some View {
        FizzIconButton(title: FizzL10n.text("刷新监听端口", "Refresh listening ports"), symbol: "arrow.clockwise", height: .compact) {
            revision += 1
        }
        .disabled(refreshing || stopping)
    }

    @ViewBuilder
    private var listenerRows: some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    listenerRow(row)
                    if row.id != rows.last?.id {
                        FizzSectionDivider()
                    }
                }
            }
        }
    }

    private func listenerRow(_ row: DeveloperListener) -> some View {
        HStack(spacing: FizzSpacing.grid) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: ":\(row.conflict.port)")
                    .font(FizzTypography.body(.semibold))
                Text(verbatim: row.label)
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(verbatim: FizzL10n.text("PID \(row.process.pid) · UID \(row.process.uid.map(String.init) ?? "未知")", "PID \(row.process.pid) · UID \(row.process.uid.map(String.init) ?? "unknown")"))
                    .font(FizzTypography.monoSmall)
                Text(verbatim: row.process.displayCommand)
                    .font(FizzTypography.monoSmall)
                    .lineLimit(2)
                    .help(row.process.displayCommand)
            }
            .textSelection(.enabled)

            Spacer(minLength: FizzSpacing.row)

            listenerActions(row)
        }
        .padding(.vertical, FizzSpacing.row)
        .disabled(stopping || refreshing)
    }

    private func listenerActions(_ row: DeveloperListener) -> some View {
        HStack(spacing: 6) {
            if let owner = row.owner, row.conflict.occupants.count == 1, !row.process.previewHosts.isEmpty {
                FizzActionButton(title: FizzL10n.text("预览", "Preview"), height: .compact) {
                    Task {
                        guard isRegistered(owner),
                              let url = await PortConflictService.previewURL(
                                  port: row.conflict.port, occupant: row.process, project: owner
                              ), isRegistered(owner) else {
                            show(.refused(FizzL10n.text("监听进程已变化，无法打开受管预览", "The listener has changed. The managed preview could not be opened.")))
                            revision += 1
                            return
                        }
                        SystemActions.openURL(url)
                    }
                }
            }
            FizzActionButton(title: FizzL10n.text("停止…", "Stop…"), height: .compact, role: .destructive) { pending = row }
                .disabled(!row.process.canStop)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func isRegistered(_ project: PreviewProject) -> Bool {
        store.projects.contains { $0.path == project.path && PreviewProject.from($0, actions: actions) == project }
    }

    private func show(_ result: PortTerminationResult) {
        ToastCenter.shared.show(result.message, symbol: result.succeeded ? "checkmark.circle" : "exclamationmark.triangle", tint: result.succeeded ? FizzTheme.statusSuccess : FizzTheme.statusWarning)
    }
}

enum PortInstrumentPhase: Equatable, Sendable {
    case running, starting, failed, idle
}

enum PortInstrumentLog {
    static let lineCount = 4
    static let maxLineLength = 160

    struct Line: Equatable, Sendable {
        var text: String
        var highlighted: Bool
    }

    /// Last few lines already held in memory. Highlight uses the full line, then the visible text is clipped.
    static func tail(_ output: String) -> [Line] {
        let normalized = output
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard normalized.contains(where: { !$0.isWhitespace }) else { return [] }
        var rows = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if rows.last?.isEmpty == true { rows.removeLast() }
        rows = rows.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return rows.suffix(lineCount).map(line)
    }

    private static func line(_ raw: String) -> Line {
        let folded = raw.lowercased()
        let highlighted = folded.contains("error") || folded.contains("failed") || folded.contains("exception")
        let text = raw.count > maxLineLength ? String(raw.prefix(maxLineLength)) + "…" : raw
        return Line(text: text, highlighted: highlighted)
    }
}

struct MiniLogWell: View {
    let output: String

    private var lines: [PortInstrumentLog.Line] { PortInstrumentLog.tail(output) }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if lines.isEmpty {
                Text(FizzL10n.text("暂无输出", "No output yet"))
                    .font(FizzTypography.micro)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                    .lineLimit(1)
            } else {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line.text)
                        .font(FizzTypography.monoSmall)
                        .foregroundStyle(line.highlighted ? FizzTheme.statusWarning : FizzTheme.controlInk)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                .fill(FizzTheme.recessedFill)
                .overlay {
                    RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                        .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.isEmpty
            ? FizzL10n.text("暂无输出", "No output yet")
            : lines.map(\.text).joined(separator: ", "))
    }
}

struct PortInstrumentCard: View {
    let portLabel: String
    let phase: PortInstrumentPhase
    let statusTitle: String
    let command: String
    let output: String
    var previewEnabled = false
    var controlEnabled = true
    let controlTitle: String
    let controlSymbol: String
    let onPreview: () -> Void
    let onCopy: () -> Void
    let onControl: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack(alignment: .center, spacing: 8) {
                Text(verbatim: portLabel)
                    .font(FizzTypography.pageTitle)
                    .lineLimit(1)
                statusMark
                Text(verbatim: statusTitle)
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            Text(verbatim: command)
                .font(FizzTypography.monoSmall)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(command)
            MiniLogWell(output: output)
            HStack(spacing: 6) {
                FizzActionButton(
                    title: FizzL10n.text("打开预览", "Open preview"),
                    symbol: "safari",
                    height: .compact,
                    prominence: previewEnabled ? .primary : .secondary,
                    action: onPreview
                )
                .disabled(!previewEnabled)
                FizzActionButton(
                    title: FizzL10n.text("复制地址", "Copy address"),
                    symbol: "doc.on.doc",
                    height: .compact,
                    action: onCopy
                )
                FizzActionButton(
                    title: controlTitle,
                    symbol: controlSymbol,
                    height: .compact,
                    action: onControl
                )
                .disabled(!controlEnabled)
            }
        }
        .padding(FizzSpacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fizzCard(radius: FizzRadius.card)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusMark: some View {
        switch phase {
        case .running, .starting:
            RunningPulseDot()
        case .failed:
            FizzStatusDot(tint: FizzTheme.statusDanger)
        case .idle:
            FizzStatusDot(tint: FizzTheme.tertiaryInk)
        }
    }
}
