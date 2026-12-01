import Darwin
import Foundation

enum MacHardwareFamily: String, Equatable, Sendable {
    case mini = "Mac mini"
    case studio = "Mac Studio"
    case bookAir = "MacBook Air"
    case bookPro = "MacBook Pro"
    case book = "MacBook"
    case iMacPro = "iMac Pro"
    case iMac = "iMac"
    case pro = "Mac Pro"
    case unknown

    static func identify(name: String?, identifier: String?) -> Self {
        func key(_ value: String) -> String { value.lowercased().filter { $0.isLetter || $0.isNumber } }
        let candidates: [Self] = [.mini, .studio, .bookAir, .bookPro, .book, .iMacPro, .iMac, .pro]
        for value in [name, identifier].compactMap({ $0 }) {
            let normalized = key(value)
            if let match = candidates.first(where: { normalized.hasPrefix(key($0.rawValue)) }) { return match }
        }
        return .unknown
    }

    var title: String { self == .unknown ? FizzL10n.text("本机", "This Mac") : rawValue }

    var symbol: String {
        switch self {
        case .mini: "macmini.fill"
        case .studio: "macstudio.fill"
        case .bookAir, .bookPro, .book: "laptopcomputer"
        case .iMacPro, .iMac: "desktopcomputer"
        case .pro: "macpro.gen3.fill"
        case .unknown: "desktopcomputer"
        }
    }

    func iconNames(identifier: String?) -> [String] {
        switch self {
        case .mini:
            let olderMini = identifier.map { $0.hasPrefix("Macmini") || ["Mac14,3", "Mac14,12"].contains($0) } ?? false
            if olderMini { return ["com.apple.macmini-2020", "com.apple.macmini-2018", "com.apple.macmini"] }
            return ["com.apple.macmini-2024", "com.apple.macmini-2020", "com.apple.macmini"]
        case .studio: return ["com.apple.macstudio"]
        case .bookAir: return ["com.apple.macbookair-13-2022-silver", "com.apple.macbookair"]
        case .bookPro: return ["com.apple.macbookpro-14-2021-silver", "com.apple.macbookpro-16-silver"]
        case .book: return ["com.apple.macbook-retina-silver", "com.apple.macbook"]
        case .iMacPro: return ["com.apple.imacpro-2017", "com.apple.imac-2021-silver"]
        case .iMac: return ["com.apple.imac-2021-silver", "com.apple.imac-unibody-27"]
        case .pro: return ["com.apple.macpro-2019", "com.apple.macpro"]
        case .unknown: return []
        }
    }
}

struct MacHardware: Equatable, Sendable {
    let family: MacHardwareFamily
    let identifier: String?

    private struct Profile: Decodable {
        struct Hardware: Decodable {
            let machine_name: String?
            let machine_model: String?
        }
        let SPHardwareDataType: [Hardware]
    }

    static func fromProfile(_ data: Data?, fallback: String? = nil) -> Self {
        let hardware = data.flatMap { try? JSONDecoder().decode(Profile.self, from: $0) }?.SPHardwareDataType.first
        let identifier = hardware?.machine_model ?? fallback
        return Self(family: .identify(name: hardware?.machine_name, identifier: identifier), identifier: identifier)
    }

    static let current = Task.detached(priority: .utility) {
        let profile = await Shell.output("/usr/sbin/system_profiler", ["SPHardwareDataType", "-detailLevel", "mini", "-json"], timeout: 4)
        return fromProfile(profile.map { Data($0.utf8) }, fallback: sysctlModel())
    }

    private static func sysctlModel() -> String? {
        var length: size_t = 0
        guard sysctlbyname("hw.model", nil, &length, nil, 0) == 0, length > 1, length < 128 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard sysctlbyname("hw.model", &buffer, &length, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
}
