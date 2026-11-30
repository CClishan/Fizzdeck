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
                            FizzActionButton(title: FizzL10n.text("启动", "Start"), height: .compact) {
                                Task { await actions.launch(project, store: store); revision += 1 }
                            }
                            .disabled(actions.isBusy(project.path) || actions.hasTrackedDevelopmentLaunch(at: project.path))
                        }
                    }
                    listenerRows
                }
            } else {
                Panel(title: FizzL10n.text("开发监听端口", "Development ports"), symbol: "network") {
                    VStack(alignment: .leading, spacing: FizzSpacing.row) {
                        scanStatus
                        if !rows.isEmpty { listenerGraph }
                    }
                } accessory: {
                    refreshButton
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

    private var listenerGraph: some View {
        let rowHeight: CGFloat = 68
        let gap: CGFloat = 8
        return HStack(spacing: 0) {
            if wide {
                let count = Set(rows.map(\.conflict.port)).count
                VStack(spacing: 5) {
                    FizzIcon(.lg, symbol: "desktopcomputer").accessibilityHidden(true)
                    Text(FizzL10n.text("本机", "This Mac")).font(FizzTypography.cardTitle)
                    Text(FizzL10n.text("\(count) 个监听端口", "\(SessionSummaryText.englishCount(count, "listening port"))"))
                        .font(FizzTypography.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .fizzSubcard()
                .frame(width: 136)
                .accessibilityElement(children: .combine)

                Canvas { context, size in
                    for (index, row) in rows.enumerated() {
                        let y = CGFloat(index) * (rowHeight + gap) + rowHeight / 2
                        var wire = Path()
                        wire.move(to: CGPoint(x: 0, y: size.height / 2))
                        wire.addCurve(to: CGPoint(x: size.width, y: y),
                                      control1: CGPoint(x: size.width * 0.52, y: size.height / 2),
                                      control2: CGPoint(x: size.width * 0.48, y: y))
                        context.stroke(wire, with: .color(Color.primary.opacity(row.owner == nil ? 0.24 : 0.48)),
                                       style: StrokeStyle(lineWidth: 1.25, dash: row.owner == nil ? [3, 3] : []))
                    }
                }
                .frame(width: 86, height: CGFloat(rows.count) * (rowHeight + gap) - gap)
                .accessibilityHidden(true).allowsHitTesting(false)
            }

            LazyVStack(spacing: gap) {
                ForEach(rows) { row in
                    HStack(spacing: FizzSpacing.row) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                FizzStatusDot(tint: FizzTheme.statusSuccess)
                                Text(verbatim: ":\(row.conflict.port)").font(FizzTypography.mono(.semibold))
                                Text(verbatim: row.label).font(FizzTypography.caption(.medium)).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Text(verbatim: row.process.displayCommand).lineLimit(1).truncationMode(.middle)
                            Text(verbatim: "PID \(row.process.pid) · UID \(row.process.uid.map(String.init) ?? "—")").foregroundStyle(.secondary)
                        }
                        .font(FizzTypography.monoSmall).textSelection(.enabled)
                        .help(row.process.displayCommand)
                        Spacer(minLength: 4)
                        listenerActions(row)
                    }
                    .padding(.horizontal, FizzSpacing.row)
                    .frame(height: rowHeight)
                    .fizzCard(radius: FizzRadius.control)
                }
            }
        }
        .disabled(stopping || refreshing)
    }

    @ViewBuilder
    private var listenerRows: some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    listenerRow(row)
                    if row.id != rows.last?.id {
                        Divider().opacity(0.25)
                    }
                }
            }
        }
    }

    private func listenerRow(_ row: DeveloperListener) -> some View {
        HStack(spacing: FizzSpacing.grid) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: ":\(row.conflict.port) · \(row.label)")
                    .font(FizzTypography.body(.medium))
                Text(verbatim: FizzL10n.text("PID \(row.process.pid) · UID \(row.process.uid.map(String.init) ?? "未知")", "PID \(row.process.pid) · UID \(row.process.uid.map(String.init) ?? "unknown")"))
                Text(verbatim: row.process.displayCommand)
                    .lineLimit(2)
                    .help(row.process.displayCommand)
            }
            .font(FizzTypography.monoSmall)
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
