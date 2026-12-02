import AppKit
import SwiftUI

struct DoctorLocalEnvironment: View {
    @Environment(RepositoryStore.self) private var store
    let wide: Bool
    let openCleanup: () -> Void
    @State private var showAllVolumes = false

    var body: some View {
        ProjectBentoGrid(allowsTwoColumns: wide) {
            DoctorLoadPanel()
            storage
        }
        DoctorToolchainPanel(report: store.machineEnv)
    }

    private var storage: some View {
        Panel(title: FizzL10n.text("储存空间", "Storage"), symbol: "internaldrive", fillHeight: true) {
            if let report = store.machineEnv, !report.volumes.isEmpty {
                let visible = report.volumes.prefix(showAllVolumes ? report.volumes.count : 3)
                LazyVGrid(columns: doctorReadoutColumns, alignment: .leading, spacing: FizzSpacing.grid) {
                    ForEach(visible) { volume in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(verbatim: volume.name).font(FizzTypography.caption).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                            DoctorReadout(value: Format.bytes(volume.free))
                            DoctorMeter(fraction: volume.usedFraction)
                            Text(FizzL10n.text("可用 · 共 \(Format.bytes(volume.total))", "Free of \(Format.bytes(volume.total))"))
                                .font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.82)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help(FizzL10n.text("\(volume.name) · 已用 \(doctorPercent(volume.usedFraction))", "\(volume.name) · \(doctorPercent(volume.usedFraction)) used"))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(volume.name)
                        .accessibilityValue(FizzL10n.text("可用 \(Format.bytes(volume.free))，共 \(Format.bytes(volume.total))，已用 \(doctorPercent(volume.usedFraction))", "\(Format.bytes(volume.free)) free of \(Format.bytes(volume.total)); \(doctorPercent(volume.usedFraction)) used"))
                    }
                }
            } else if store.machineEnv == nil {
                ProgressView().controlSize(.small).accessibilityLabel(FizzL10n.text("读取储存空间", "Reading storage"))
            } else {
                Text(FizzL10n.text("无法读取储存空间", "Storage unavailable"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        } accessory: {
            if let count = store.machineEnv?.volumes.count, count > 3 {
                FizzActionButton(title: showAllVolumes ? FizzL10n.text("收起", "Collapse") : FizzL10n.text("另外 \(count - 3) 个", "\(count - 3) more"), height: .compact) {
                    showAllVolumes.toggle()
                }
            }
            FizzActionButton(title: FizzL10n.text("磁盘清理", "Disk cleanup"), symbol: "chevron.down", height: .compact, action: openCleanup)
        }
    }
}

private struct DoctorLoadPanel: View {
    @Environment(\.scenePhase) private var phase
    @State private var load: MachineLoad?
    @State private var cpu: Double?

    var body: some View {
        Panel(title: FizzL10n.text("当前负载", "Current load"), symbol: "chart.bar.xaxis", fillHeight: true) {
            LazyVGrid(columns: doctorReadoutColumns, alignment: .leading) {
                metric("CPU", value: doctorPercent(cpu), fraction: cpu)
                let used = load?.memoryUsed
                let memory = used.map { Format.bytes(Int64(clamping: $0)) } ?? "—"
                let fraction = used.flatMap { used in load.flatMap { $0.memoryTotal > 0 ? Double(used) / Double($0.memoryTotal) : nil } }
                metric(FizzL10n.text("内存", "Memory"), value: memory, fraction: fraction)
                    .help(FizzL10n.text("活跃、有线及压缩内存估算", "Estimated active, wired, and compressed memory"))
                let gpu = load?.gpuFraction
                metric("GPU", value: doctorPercent(gpu), fraction: gpu)
                    .help(gpu == nil
                        ? FizzL10n.text("暂未读到 GPU 利用率", "GPU utilization is unavailable")
                        : FizzL10n.text("驱动报告的 GPU 利用率；多块 GPU 时显示最高值", "Driver GPU utilization; shows the busiest GPU when there is more than one"))
            }
        }
        .task(id: phase) {
            guard phase == .active else { return }
            cpu = nil
            var previous: MachineLoad.CPU?
            while !Task.isCancelled {
                let sample = await Task.detached(priority: .utility) { MachineLoad.read() }.value
                guard !Task.isCancelled else { return }
                load = sample
                cpu = sample.cpu.flatMap { ticks in previous.flatMap { ticks.fraction(since: $0) } }
                let delay: Duration = previous == nil && sample.cpu != nil ? .milliseconds(400) : .seconds(3)
                previous = sample.cpu
                do { try await Task.sleep(for: delay) } catch { return }
            }
        }
    }

    private func metric(_ title: String, value: String, fraction: Double?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(FizzTypography.caption).foregroundStyle(.secondary)
            DoctorReadout(value: value)
            DoctorMeter(fraction: fraction)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

}

private func doctorPercent(_ fraction: Double?) -> String {
    guard let fraction, fraction.isFinite else { return "—" }
    return min(1, max(0, fraction)).formatted(.percent.precision(.fractionLength(0)).locale(FizzL10n.locale))
}

private var doctorReadoutColumns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: FizzSpacing.grid, alignment: .topLeading), count: 3)
}

private struct DoctorReadout: View {
    let value: String

    var body: some View {
        Text(verbatim: value).font(FizzTypography.codeFont(21, weight: .semibold))
            .lineLimit(1).minimumScaleFactor(0.7)
    }
}

struct DoctorMeter: View {
    let fraction: Double?

    private var tint: Color {
        guard let fraction, fraction.isFinite else { return FizzTheme.secondaryInk }
        if fraction >= 0.85 { return FizzTheme.statusDanger }
        if fraction >= 0.60 { return FizzTheme.statusWarning }
        return FizzTheme.statusSuccess
    }

    var body: some View {
        FizzRasterMeter(fraction: fraction ?? 0, ticks: 42, tint: tint, trackTint: FizzTheme.controlInk.opacity(0.16))
            .frame(height: 7)
    }
}

private struct DoctorToolchainPanel: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.colorScheme) private var scheme
    let report: MachineEnvironmentReport?

    @State private var showGitIdentity = false
    @State private var gitName = ""
    @State private var gitEmail = ""
    @State private var saving = false

    var body: some View {
        Panel(title: FizzL10n.text("开发工具链", "Developer tools"), symbol: "terminal") {
            if let report {
                toolGroup(FizzL10n.text("环境", "Environment")) {
                    ForEach(report.environmentTools) { item in environmentTool(item) }
                }
                if !report.agentTools.isEmpty {
                    FizzSectionDivider()
                    toolGroup("Agent") {
                        ForEach(report.agentTools) { toolInfo in
                            let mark = ConversationModelMark(model: nil, tool: DetectedTool(rawValue: toolInfo.id))
                            DoctorToolChip(item: toolInfo,
                                           image: mark?.image, template: mark?.usesTemplate(dark: scheme == .dark) ?? true,
                                           ink: mark?.templateInk ?? FizzTheme.violetInk)
                        }
                    }
                }
                if report.needsGitIdentity { identityForm(report) }
            } else {
                ProgressView(FizzL10n.text("正在检查本机工具链…", "Checking local tools…")).controlSize(.small)
            }
        }
    }

    private func environmentTool(_ item: MachineToolStatus) -> some View {
        let ink: Color = switch item.id {
        case "git": FizzTheme.amberInk
        case "node": FizzTheme.greenInk
        case "python": FizzTheme.blueInk
        default: FizzTheme.secondaryInk
        }
        return DoctorToolChip(item: item, image: RuntimeToolMark.image(for: item.id), ink: ink)
    }

    private func toolGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: FizzSpacing.row) {
            Text(title).font(FizzTypography.caption(.medium)).foregroundStyle(.secondary)
                .frame(width: FizzL10n.isEnglish ? 77 : 47, height: 25, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: FizzSpacing.row) { content() }
        }
    }

    private func identityForm(_ report: MachineEnvironmentReport) -> some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack(spacing: FizzSpacing.row) {
                Text(FizzL10n.text("Git 缺少作者名和邮箱", "Git is missing an author name and email"))
                    .font(FizzTypography.caption(.medium))
                Spacer(minLength: 0)
                FizzActionButton(title: showGitIdentity ? FizzL10n.text("收起", "Collapse") : FizzL10n.text("去设置", "Set up"), height: .compact) {
                    gitName = report.gitUserName ?? ""
                    gitEmail = report.gitUserEmail ?? ""
                    showGitIdentity.toggle()
                }
            }
            if showGitIdentity {
                let name = FizzL10n.text("作者名", "Author name")
                let email = FizzL10n.text("邮箱", "Email")
                ViewThatFits(in: .horizontal) {
                    HStack { identityFields(name: name, email: email) }
                    VStack(alignment: .leading) { identityFields(name: name, email: email) }
                }
                .textFieldStyle(.roundedBorder)
            }
        }
        .fizzSubcard()
    }

    @ViewBuilder private func identityFields(name: String, email: String) -> some View {
        TextField(name, text: $gitName).fizzQuietFocus().frame(minWidth: 110)
        TextField(email, text: $gitEmail).fizzQuietFocus().frame(minWidth: 150)
        FizzActionButton(title: saving ? FizzL10n.text("保存中…", "Saving…") : FizzL10n.text("保存", "Save"), height: .compact, prominence: .primary) {
            Task {
                saving = true
                defer { saving = false }
                let result = await DoctorService.configureGitIdentity(name: gitName, email: gitEmail)
                ToastCenter.shared.show(result.message, symbol: result.succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                                        tint: result.succeeded ? FizzTheme.statusSuccess : FizzTheme.statusWarning)
                if result.succeeded {
                    showGitIdentity = false
                    await store.refreshMachineEnvironment()
                }
            }
        }
        .disabled(saving)
    }
}

enum DoctorToolChipInteraction {
    static func explains(_ mode: CopyMode) -> Bool { mode == .plain }

    static func help(mode: CopyMode, title: String, path: String?, status: String) -> String {
        if explains(mode) {
            FizzL10n.text("了解 \(title)", "About \(title)")
        } else {
            path ?? status
        }
    }

    static func keepsDetailsOpen(_ showing: Bool, after mode: CopyMode) -> Bool {
        mode == .pro ? false : showing
    }
}

private struct DoctorToolChip: View {
    let item: MachineToolStatus
    let image: NSImage?
    var template = true
    let ink: Color

    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var showingDetails = false
    @State private var hovering = false

    private var status: String { item.label ?? FizzL10n.text("未检测到", "Not found") }
    private var explains: Bool { DoctorToolChipInteraction.explains(copyMode) }

    var body: some View {
        Group {
            if explains {
                Button { showingDetails.toggle() } label: {
                    chip(highlighted: hovering || showingDetails)
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .accessibilityLabel(item.title)
                .accessibilityValue(status)
                .help(DoctorToolChipInteraction.help(mode: copyMode, title: item.title, path: item.path, status: status))
                .popover(isPresented: $showingDetails) { details }
            } else {
                chip(highlighted: false)
                    .help(DoctorToolChipInteraction.help(mode: copyMode, title: item.title, path: item.path, status: status))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(item.title)
                    .accessibilityValue(status)
            }
        }
        .onChange(of: copyMode) { _, mode in
            showingDetails = DoctorToolChipInteraction.keepsDetailsOpen(showingDetails, after: mode)
        }
    }

    private func chip(highlighted: Bool) -> some View {
        HStack(spacing: 5) {
            mark(size: 13)
                .opacity(item.label == nil ? 0.55 : 1)
            Text(verbatim: item.title).font(FizzTypography.caption(.semibold))
            Text(verbatim: status).font(FizzTypography.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(highlighted ? FizzTheme.selectedFill : FizzTheme.mutedFill,
                    in: RoundedRectangle(cornerRadius: FizzRadius.control))
        .contentShape(RoundedRectangle(cornerRadius: FizzRadius.control))
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(spacing: FizzSpacing.row) {
                mark(size: 26)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: item.title).font(FizzTypography.cardTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: status).font(FizzTypography.caption).foregroundStyle(.secondary)
                        .help(item.path ?? status)
                }
            }
            if let introduction = item.introduction {
                Text(verbatim: introduction).font(FizzTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 240, alignment: .leading)
        .padding(FizzSpacing.panel)
    }

    private func mark(size: CGFloat) -> some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().renderingMode(template ? .template : .original).scaledToFit()
            } else {
                FizzIcon(size > 13 ? .lg : .sm, symbol: "terminal", ink: ink)
            }
        }
        .frame(width: size, height: size)
        .foregroundStyle(ink)
        .accessibilityHidden(true)
    }
}

@MainActor enum RuntimeToolMark {
    private static let images: [String: NSImage] = {
        let main = Bundle.main
        let packaged = main.bundleURL.pathExtension == "app" && main.executableURL?.lastPathComponent == "FizzDeck"
        let bundle = packaged ? main : Bundle.module
        let folder = packaged ? "Icons/Tools" : "Tools"
        let urls = bundle.urls(forResourcesWithExtension: "svg", subdirectory: folder) ?? []
        return urls.reduce(into: [:]) { images, url in
            images[url.deletingPathExtension().lastPathComponent] = NSImage(contentsOf: url)
        }
    }()

    static func image(for toolID: String) -> NSImage? {
        let name = switch toolID {
        case "node": "nodedotjs"
        case "rustc", "cargo": "rust"
        case "java": "openjdk"
        case "brew": "homebrew"
        default: toolID
        }
        return images[name]
    }
}
