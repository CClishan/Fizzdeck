import AppKit
import Darwin
import UniformTypeIdentifiers

/// Finder's device type supplies the artwork for this hardware model, including newer Macs.
struct DiscoveryMac {
    let model: String?
    let name: String?
    let chip: String?
    let artwork: NSImage?

    @MainActor static let current: Self = {
        let model = systemString("hw.model")
        let type = model.flatMap(deviceType(for:))
        return Self(model: model, name: type?.localizedDescription, chip: systemString("machdep.cpu.brand_string"),
                    artwork: type.map { NSWorkspace.shared.icon(for: $0) })
    }()

    static func deviceType(for model: String) -> UTType? {
        guard let mac = UTType("com.apple.mac"),
              let type = UTType(tag: model, tagClass: UTTagClass(rawValue: "com.apple.device-model-code"), conformingTo: mac),
              type.isDeclared else { return nil }
        return type
    }

    private static func systemString(_ key: String) -> String? {
        var size = 0
        guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(key, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(validatingCString: buffer)
    }
}
